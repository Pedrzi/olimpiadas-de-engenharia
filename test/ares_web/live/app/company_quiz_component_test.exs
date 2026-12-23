defmodule AresWeb.CompanyQuizComponentTest do
  use ExUnit.Case, async: true

  alias AresWeb.CompanyQuizComponent

  describe "validate_company_qr/2" do
    setup do
      %{company: %{id: "comp-123", name: "Acme Corp"}}
    end

    test "accepts matching oe_company JSON with default secret", %{company: company} do
      code = ~s({"type":"oe_company","qr_secret":"company-comp-123"})
      assert :ok = CompanyQuizComponent.validate_company_qr(code, company)
    end

    test "accepts matching oe_company JSON with company id", %{company: company} do
      code = ~s({"type":"oe_company","qr_secret":"comp-123"})
      assert :ok = CompanyQuizComponent.validate_company_qr(code, company)
    end

    test "accepts matching raw secret for manual entry", %{company: company} do
      assert :ok = CompanyQuizComponent.validate_company_qr("company-comp-123", company)
    end

    test "rejects another company's QR secret", %{company: company} do
      code = ~s({"type":"oe_company","qr_secret":"other-company"})
      assert {:error, :wrong_company} = CompanyQuizComponent.validate_company_qr(code, company)
    end

    test "rejects non-company QR payload", %{company: company} do
      code = ~s({"type":"oe_tool","tool_id":"tool-1"})
      assert {:error, :not_company} = CompanyQuizComponent.validate_company_qr(code, company)
    end

    test "rejects empty QR code", %{company: company} do
      assert {:error, :empty} = CompanyQuizComponent.validate_company_qr("   ", company)
    end
  end

  describe "register_company_visit/2" do
    test "awards default mock Olímpico reward when user has a team" do
      user = %{id: "user-1", team_id: "team-1"}
      company = %{id: "comp-1", name: "Acme Corp"}

      assert {:ok,
              %{
                company_id: "comp-1",
                user_id: "user-1",
                has_team: true,
                awarded_olimpicos: 15
              }} = CompanyQuizComponent.register_company_visit(user, company)
    end

    test "awards company.reward_olimpicos when present and user has a team" do
      user = %{id: "user-1", team_id: "team-1"}
      company = %{id: "comp-1", name: "Acme Corp", reward_olimpicos: 30}

      assert {:ok, %{has_team: true, awarded_olimpicos: 30}} =
               CompanyQuizComponent.register_company_visit(user, company)
    end

    test "does not award Olímpicos when user has no team" do
      user = %{id: "user-2", team_id: nil}
      company = %{id: "comp-1", name: "Acme Corp", reward_olimpicos: 30}

      assert {:ok, %{has_team: false, awarded_olimpicos: 0}} =
               CompanyQuizComponent.register_company_visit(user, company)
    end
  end

  describe "missing_cv?/1" do
    test "returns true when user has nil or empty cv" do
      assert CompanyQuizComponent.missing_cv?(%{id: "u1", cv: nil})
      assert CompanyQuizComponent.missing_cv?(%{id: "u2", cv: ""})
      assert CompanyQuizComponent.missing_cv?(%{id: "u3"})
    end

    test "returns false when user has a cv or user is nil" do
      refute CompanyQuizComponent.missing_cv?(%{id: "u1", cv: %{file_name: "cv.pdf"}})
      refute CompanyQuizComponent.missing_cv?(nil)
    end
  end
end
