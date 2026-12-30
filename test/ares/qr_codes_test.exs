defmodule Ares.QrCodesTest do
  use ExUnit.Case, async: true

  alias Ares.QrCodes

  describe "encode_participant_token/1 and decode_qr/1" do
    test "round-trips a signed participant token" do
      user = %{
        id: "11111111-1111-1111-1111-111111111111",
        team_id: "22222222-2222-2222-2222-222222222222"
      }

      token = QrCodes.encode_participant_token(user)

      assert {:ok,
              {:participant,
               %{
                 user_id: "11111111-1111-1111-1111-111111111111",
                 team_id: "22222222-2222-2222-2222-222222222222"
               }}} = QrCodes.decode_qr("  #{token}  ")
    end

    test "does not accept an unsigned participant code" do
      code = ~s({"type":"oe_user","user_id":"u1","team_id":"t1"})
      assert {:ok, {:raw, ^code}} = QrCodes.decode_qr(code)
    end

    test "decodes oe_company and oe_tool JSON payloads" do
      assert {:ok, {:company, %{qr_secret: "sec-123"}}} =
               QrCodes.decode_qr(~s({"type":"oe_company","qr_secret":"sec-123"}))

      assert {:ok, {:tool, %{tool_id: "tool-9"}}} =
               QrCodes.decode_qr(~s({"type":"oe_tool","tool_id":"tool-9"}))
    end

    test "returns raw payload for plain codes and error for empty input" do
      assert {:ok, {:raw, "ferro-soldar-01"}} = QrCodes.decode_qr("ferro-soldar-01")
      assert {:error, :empty} = QrCodes.decode_qr("   ")
      assert {:error, :invalid} = QrCodes.decode_qr(nil)
    end
  end

  describe "to_svg/2" do
    test "renders valid SVG markup" do
      svg = QrCodes.to_svg("hello-oe", width: 180)
      assert svg =~ "<svg"
      assert svg =~ "</svg>"
    end
  end
end
