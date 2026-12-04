defmodule FgtidaTerminology.Auth.Codes do
  @moduledoc """
  One-time sign-in codes. A code is 6 digits, valid for 10 minutes and usable once. Only
  a SHA-256 hash of (address, code) is kept, in a protected ETS table owned by this
  process, so a code exists in plain text only in the email. After 5 wrong codes the
  address is locked for 15 minutes, and a new code can be requested at most once a minute.
  """
  use GenServer

  @table :fgtida_signin_codes
  @ttl 600
  @max_wrong 5
  @lock 900
  @resend 60

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  def table, do: @table

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :protected, :set])
    {:ok, nil}
  end

  @doc "Issue a code for a normalized address. Returns `{:ok, code}` or `{:error, :too_soon | :locked}`."
  def issue(email, now \\ now()), do: GenServer.call(__MODULE__, {:issue, email, now})

  @doc "Check a code. Returns `:ok`, `{:error, :invalid}` or `{:error, :locked}`."
  def verify(email, code, now \\ now()),
    do: GenServer.call(__MODULE__, {:verify, email, code, now})

  @doc "Forget everything (tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def handle_call({:issue, email, now}, _from, s) do
    rec = lookup(email, now)

    cond do
      rec[:locked_until] && rec.locked_until > now ->
        {:reply, {:error, :locked}, s}

      rec[:issued_at] && now - rec.issued_at < @resend ->
        {:reply, {:error, :too_soon}, s}

      true ->
        code = new_code()

        :ets.insert(
          @table,
          {email,
           %{
             hash: hash(email, code),
             expires: now + @ttl,
             issued_at: now,
             wrong: Map.get(rec, :wrong, 0),
             locked_until: nil
           }}
        )

        {:reply, {:ok, code}, s}
    end
  end

  def handle_call({:verify, email, code, now}, _from, s) do
    rec = lookup(email, now)

    reply =
      cond do
        rec == %{} ->
          {:error, :invalid}

        rec.locked_until && rec.locked_until > now ->
          {:error, :locked}

        (rec.hash && now <= rec.expires) and
            Plug.Crypto.secure_compare(hash(email, to_string(code)), rec.hash) ->
          :ets.delete(@table, email)
          :ok

        true ->
          wrong = rec.wrong + 1
          locked = if wrong >= @max_wrong, do: now + @lock, else: nil
          :ets.insert(@table, {email, %{rec | wrong: wrong, locked_until: locked}})
          if locked, do: {:error, :locked}, else: {:error, :invalid}
      end

    {:reply, reply, s}
  end

  def handle_call(:reset, _from, s) do
    :ets.delete_all_objects(@table)
    {:reply, :ok, s}
  end

  # A lock that has run out is cleared with its wrong-code count, so the next mistake
  # starts a fresh count instead of locking the address again at once.
  defp lookup(email, now) do
    case :ets.lookup(@table, email) do
      [{_, %{locked_until: l} = rec}] when is_integer(l) and l <= now ->
        %{rec | locked_until: nil, wrong: 0}

      [{_, rec}] ->
        rec

      [] ->
        %{}
    end
  end

  defp new_code do
    <<n::unsigned-32>> = :crypto.strong_rand_bytes(4)
    n |> rem(1_000_000) |> Integer.to_string() |> String.pad_leading(6, "0")
  end

  defp hash(email, code), do: :crypto.hash(:sha256, email <> ":" <> code)
  defp now, do: System.system_time(:second)
end
