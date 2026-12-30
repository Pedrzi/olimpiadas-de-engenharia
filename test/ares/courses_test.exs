defmodule Ares.CoursesTest do
  use ExUnit.Case, async: true

  alias Ares.Courses

  test "search ignores case and accents and always offers Outro" do
    assert "Licenciatura em Engenharia Informática" in Courses.search("informatica LIC")
    assert List.last(Courses.search("informatica")) == "Outro"
    assert Courses.search("medicina") == ["Outro"]
  end

  test "an empty search returns every course" do
    assert Courses.search("") == Courses.list()
  end
end
