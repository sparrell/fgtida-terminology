defmodule FgtidaTerminology.RateLimit do
  @moduledoc """
  Fixed-window request counters (threat model D1, D2; ISC-198, ISC-199).

  The counts live in an ETS table owned by this process, in memory, like the sign-in
  codes. That holds because the site runs on exactly one machine (threat model E3); a
  restart clears them, as it clears every session.

  `hit/5` counts one request for a key in a bucket and says whether it is within the
  limit. Old windows are swept every ten minutes. When `rate_limit: [enabled: false]`
  is set (the test config, so ordinary tests can sign in freely), every hit is allowed.
  """
  use GenServer

  @table :fgtida_rate_limit
  @sweep_ms 600_000

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :public, :set, write_concurrency: true])
    Process.send_after(self(), :sweep, @sweep_ms)
    {:ok, nil}
  end

  @doc """
  Count one request for `key` in `bucket`, allowing `limit` per `window` seconds.
  Returns `:ok`, or `{:error, retry_after_seconds}` once the limit is passed.
  """
  def hit(bucket, key, limit, window, now \\ System.system_time(:second)) do
    if enabled?() do
      idx = div(now, window)
      ends = (idx + 1) * window
      k = {bucket, key, idx}
      n = :ets.update_counter(@table, k, {2, 1}, {k, 0, ends})
      if n > limit, do: {:error, ends - now}, else: :ok
    else
      :ok
    end
  end

  @doc "Forget every count (tests)."
  def reset, do: :ets.delete_all_objects(@table) && :ok

  defp enabled?,
    do: Keyword.get(Application.get_env(:fgtida_terminology, :rate_limit, []), :enabled, true)

  @impl true
  def handle_info(:sweep, s) do
    now = System.system_time(:second)
    :ets.select_delete(@table, [{{:_, :_, :"$1"}, [{:"=<", :"$1", now}], [true]}])
    Process.send_after(self(), :sweep, @sweep_ms)
    {:noreply, s}
  end
end
