defmodule FgtidaTerminology.ProposalGuard do
  @moduledoc """
  One proposal, one pull request (ISC-324, ISC-325).

  Opening a pull request takes several GitHub calls, so a proposer who clicks again, or a
  browser that resubmits, used to open the same proposal two or more times (#40 to #43).
  Each proposal is keyed by the editor and everything they typed. The first request
  claims the key; a repeat while it is being sent waits for its result, and a repeat
  after it is sent gets the same link. A failure releases the key so the proposer can
  try again at once.

  Like the rate limits and sign-in codes, this lives in an ETS table in memory, which
  holds because the site runs on exactly one machine (threat model E3).
  """
  use GenServer

  @table :fgtida_proposal_guard
  @ttl_s 3600
  @wait_ms 60_000
  @poll_ms 250
  @sweep_ms 600_000

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :public, :set])
    Process.send_after(self(), :sweep, @sweep_ms)
    {:ok, nil}
  end

  @doc "The key for one editor's proposal: a hash of the editor and every field they sent."
  def key(editor, p) do
    parts = [editor.email, p.term, p.text, p.source, p.clause, p.abbreviation, p.note]
    :crypto.hash(:sha256, :erlang.term_to_binary(parts))
  end

  @doc """
  Run `fun` (which opens the pull request) once per key. Returns what `fun` returned,
  or for a repeat `{:ok, url}` of the first one. A repeat that outwaits the first
  gets `{:error, reason}` and opens nothing.
  """
  def once(key, fun, now \\ System.system_time(:second)) do
    if :ets.insert_new(@table, {key, :pending, now + @ttl_s}) do
      result =
        try do
          fun.()
        rescue
          e ->
            :ets.delete(@table, key)
            reraise e, __STACKTRACE__
        end

      case result do
        {:ok, url} -> :ets.insert(@table, {key, {:done, url}, now + @ttl_s})
        _ -> :ets.delete(@table, key)
      end

      result
    else
      wait(key, fun, System.monotonic_time(:millisecond) + @wait_ms)
    end
  end

  defp wait(key, fun, deadline) do
    now = System.system_time(:second)

    case :ets.lookup(@table, key) do
      [{^key, {:done, url}, exp}] when exp > now ->
        {:ok, url}

      [{^key, :pending, exp}] when exp > now ->
        if System.monotonic_time(:millisecond) < deadline do
          Process.sleep(@poll_ms)
          wait(key, fun, deadline)
        else
          {:error,
           [
             "This proposal is already being sent. Wait a minute, then check the pull requests before sending it again."
           ]}
        end

      # Gone (the first one failed) or expired: this request may send it.
      _ ->
        :ets.delete(@table, key)
        once(key, fun)
    end
  end

  @doc "Forget every proposal (tests)."
  def reset, do: :ets.delete_all_objects(@table) && :ok

  @impl true
  def handle_info(:sweep, s) do
    now = System.system_time(:second)
    :ets.select_delete(@table, [{{:_, :_, :"$1"}, [{:"=<", :"$1", now}], [true]}])
    Process.send_after(self(), :sweep, @sweep_ms)
    {:noreply, s}
  end
end
