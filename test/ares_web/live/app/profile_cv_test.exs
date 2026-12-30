defmodule AresWeb.AppLive.ProfileCvTest do
  use AresWeb.ConnCase, async: true

  import Ares.AccountsFixtures
  import Phoenix.LiveViewTest

  alias Ares.Accounts
  alias Ares.Uploaders.CV

  setup %{conn: conn} do
    user = user_fixture()
    on_exit(fn -> File.rm_rf!("priv/uploads/attendees/cvs/#{user.id}") end)

    {:ok, view, _html} = conn |> log_in_user(user) |> live(~p"/app/profile")
    %{view: view, user: user}
  end

  defp upload_pdf(view) do
    view
    |> file_input("#profile_info_form", :cv, [
      %{name: "cv.pdf", content: "%PDF-1.4 teste", type: "application/pdf"}
    ])
    |> render_upload("cv.pdf")
  end

  test "only PDF files are accepted", %{view: view} do
    assert CV.validate({%{file_name: "cv.PDF"}, nil})
    refute CV.validate({%{file_name: "cv.docx"}, nil})
    assert has_element?(view, "#profile_info_form input[type='file'][accept='.pdf']")
  end

  test "does not save the CV without consent", %{view: view, user: user} do
    upload_pdf(view)

    assert view |> form("#profile_info_form") |> render_submit() =~ "Aceita a autorização RGPD"
    refute Accounts.get_user!(user.id).cv
  end

  test "saves the CV with consent", %{view: view, user: user} do
    upload_pdf(view)
    assert has_element?(view, "#profile_info_form button[disabled]", "Guardar")

    form = form(view, "#profile_info_form", %{rgpd_accepted: "true"})
    render_change(form)
    refute has_element?(view, "#profile_info_form button[disabled]", "Guardar")

    assert render_submit(form) =~ "CV carregado com sucesso."
    assert Accounts.get_user!(user.id).cv.file_name == "cv.pdf"
  end
end
