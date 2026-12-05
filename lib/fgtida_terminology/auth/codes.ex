defmodule FgtidaTerminology.Auth.Codes do
  @moduledoc """
  One-time sign-in codes. A code is 6 digits, valid for 10 minutes and usable once. Only
  a SHA-256 hash of (address, code) is kept, in a protected ETS table owned by this
  process, so a code exists in plain text only in the email. After 5 wrong codes the
  address is locked for 15 minutes, and a new code can be requested at most once a minute.
  Each further lockout within 24 hours of the last one is four times longer (1 hour, then
  4 hours, capped at 24), so guessing is held to a few dozen tries a day (ISC-184).

  A code is bound to the browser that asked for it: the caller passes a random value kept
  in that browser's session, and it is part of the hash, so the code fails anywhere else
  (ISC-188).

  This process also holds what ends sessions early (ISC-189): a boot id, new on every
  start, so a restart ends every session, and a per-address generation that sign-out
  raises, so every copy of that editor's session cookie stops working.
  """
  use GenServer

  @table :fgtida_signin_codes
  @ttl 600
  @max_wrong 5
  @lock 900
  @resend 60
  @strike_window 86_400
  @max_lock 86_400

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  def table, do: @table

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :protected, :set])
    :persistent_term.put({__MODULE__, :boot}, Base.url_encode64(:crypto.strong_rand_bytes(12)))
    {:ok, nil}
  end

  @doc "Issue a code for a normalized address. Returns `{:ok, code}` or `{:error, :too_soon | :locked}`."
  def issue(email, now \\ now(), binding \\ ""),
    do: GenServer.call(__MODULE__, {:issue, email, now, binding})

  @doc "Check a code. Returns `:ok`, `{:error, :invalid}` or `{:error, :locked}`."
  def verify(email, code, now \\ now(), binding \\ ""),
    do: GenServer.call(__MODULE__, {:verify, email, code, now, binding})

  @doc "This run's boot id; a session from another run is not valid (ISC-189)."
  def boot, do: :persistent_term.get({__MODULE__, :boot})

  @doc "The address's session generation; sign-out raises it (ISC-189)."
  def gen(email) do
    case :ets.lookup(@table, {:gen, email}) do
      [{_, n}] -> n
      [] -> 0
    end
  end

  @doc "End every session of this address."
  def revoke(email), do: GenServer.call(__MODULE__, {:revoke, email})

  @doc "Forget everything (tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def handle_call({:revoke, email}, _from, s) do
    {:reply, :ets.insert(@table, {{:gen, email}, gen(email) + 1}), s}
  end

  def handle_call({:issue, email, now, binding}, _from, s) do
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
             hash: hash(email, binding, code),
             expires: now + @ttl,
             issued_at: now,
             wrong: Map.get(rec, :wrong, 0),
             locked_until: nil,
             strikes: Map.get(rec, :strikes, 0),
             last_lock_at: Map.get(rec, :last_lock_at)
           }}
        )

        {:reply, {:ok, code}, s}
    end
  end

  def handle_call({:verify, email, code, now, binding}, _from, s) do
    rec = lookup(email, now)

    reply =
      cond do
        rec == %{} ->
          {:error, :invalid}

        rec.locked_until && rec.locked_until > now ->
          {:error, :locked}

        (rec.hash && now <= rec.expires) and
            Plug.Crypto.secure_compare(hash(email, binding, to_string(code)), rec.hash) ->
          :ets.delete(@table, email)
          :ok

        true ->
          wrong = rec.wrong + 1

          rec =
            if wrong >= @max_wrong do
              recent = rec[:last_lock_at] && now - rec.last_lock_at < @strike_window
              strikes = if recent, do: Map.get(rec, :strikes, 0), else: 0
              lock = min(@lock * Integer.pow(4, strikes), @max_lock)

              Map.merge(rec, %{
                wrong: wrong,
                locked_until: now + lock,
                strikes: strikes + 1,
                last_lock_at: now
              })
            else
              %{rec | wrong: wrong}
            end

          :ets.insert(@table, {email, rec})
          if rec.locked_until, do: {:error, :locked}, else: {:error, :invalid}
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

  defp hash(email, binding, code),
    do: :crypto.hash(:sha256, email <> ":" <> binding <> ":" <> code)

  defp now, do: System.system_time(:second)
end
