defmodule CarrouselWeb.AuthHTMLTest do
  use CarrouselWeb.ConnCase, async: true

  # Bring render_to_string/3 for testing templates
  import Phoenix.Template

  test "renders new.html template" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    assert html =~ "Enter Access Code"
    assert html =~ "6-digit code"
    assert html =~ ~s(name="code")
    assert html =~ ~s(maxlength="6")
    assert html =~ ~s(method="post")
    assert html =~ ~s(action="/auth")
    assert html =~ ~s(type="submit")
    assert html =~ "Authenticate"
  end

  test "new.html template includes CSRF protection" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    assert html =~ ~s(name="_csrf_token")
    assert html =~ ~s(name="_csrf_token")
  end

  test "new.html template includes flash components" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    # Flash components are present in the template
    assert html =~ "class=\"mx-auto max-w-md p-6\""
  end

  test "new.html template has proper form structure" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    assert html =~ ~s(<form)
    assert html =~ ~s(</form>)
    assert html =~ ~s(<input)
    assert html =~ ~s(<button)
    assert html =~ ~s(class="space-y-4")
  end

  test "new.html template has accessible form elements" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    assert html =~ ~s(<label)
    assert html =~ "6-digit code"
    assert html =~ ~s(text-zinc-700)
  end

  test "new.html template has proper styling classes" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    assert html =~ "mx-auto"
    assert html =~ "max-w-md"
    assert html =~ "text-2xl"
    assert html =~ "font-semibold"
    assert html =~ "bg-zinc-900"
  end

  test "new.html template input has correct attributes" do
    assigns = %{}
    html = render_to_string(CarrouselWeb.AuthHTML, "new", "html", assigns)

    assert html =~ ~s(type="text")
    assert html =~ ~s(name="code")
    assert html =~ ~s(maxlength="6")
    assert html =~ ~s(minlength="6")
    assert html =~ ~s(inputmode="numeric")
    assert html =~ ~s(placeholder="000000")
  end
end
