defmodule Ares.QrCodes do
  @moduledoc """
  Encoding, decoding and SVG rendering for OE QR codes (participants, companies and tools).
  """

  @participant_salt "oe_participant_qr_v1"
  @participant_max_age 30 * 24 * 60 * 60

  @doc """
  Signs a compact token representing a participant (user_id and team_id).
  """
  def encode_participant_token(%{id: user_id} = user) do
    payload = %{"user_id" => user_id, "team_id" => Map.get(user, :team_id)}
    Phoenix.Token.sign(AresWeb.Endpoint, @participant_salt, payload)
  end

  @doc """
  Decodes a scanned or manually entered QR code payload into a tagged tuple.
  """
  def decode_qr(raw_code) when is_binary(raw_code) do
    trimmed = String.trim(raw_code)

    if trimmed == "" do
      {:error, :empty}
    else
      verify_participant_token(trimmed) || decode_json_payload(trimmed)
    end
  end

  def decode_qr(_), do: {:error, :invalid}

  @doc """
  Renders an SVG string for any QR code payload.
  """
  def to_svg(payload, opts \\ []) when is_binary(payload) do
    width = Keyword.get(opts, :width, 220)

    payload
    |> EQRCode.encode(:m)
    |> EQRCode.svg(width: width, color: "#111111", background_color: "#FFFFFF")
  end

  defp verify_participant_token(token) do
    case Phoenix.Token.verify(AresWeb.Endpoint, @participant_salt, token,
           max_age: @participant_max_age
         ) do
      {:ok, %{"user_id" => user_id} = data} ->
        {:ok, {:participant, %{user_id: user_id, team_id: Map.get(data, "team_id")}}}

      _ ->
        nil
    end
  end

  defp decode_json_payload(trimmed) do
    case Jason.decode(trimmed) do
      {:ok, %{"type" => "oe_user", "user_id" => user_id} = data} ->
        {:ok, {:participant, %{user_id: user_id, team_id: Map.get(data, "team_id")}}}

      {:ok, %{"type" => "oe_company", "qr_secret" => secret}} ->
        {:ok, {:company, %{qr_secret: secret}}}

      {:ok, %{"type" => "oe_tool", "tool_id" => tool_id}} ->
        {:ok, {:tool, %{tool_id: tool_id}}}

      _ ->
        {:ok, {:raw, trimmed}}
    end
  end
end
