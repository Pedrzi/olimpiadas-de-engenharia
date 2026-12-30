defmodule AresWeb.Components.BottomNav do
  @moduledoc """
  Bottom navigation bar component for mobile views.
  """
  use Phoenix.Component
  import AresWeb.CoreComponents

  alias AresWeb.Navigation

  attr :user, :map, default: nil
  attr :current_path, :string, default: nil

  def bottom_nav(assigns) do
    ~H"""
    <nav
      :if={@user}
      id="bottom-nav"
      class="fixed bottom-0 left-0 right-0 z-50 border-t border-line bg-background/95 backdrop-blur md:hidden"
    >
      <div class="mx-auto flex h-16 max-w-md items-center justify-around px-2">
        <.nav_item
          :for={item <- Navigation.items(@user)}
          label={item.label}
          icon={item.icon}
          path={item.path}
          active={String.starts_with?(@current_path || "", item.path)}
        />
      </div>
    </nav>
    """
  end

  attr :label, :string, required: true
  attr :icon, :string, required: true
  attr :path, :string, required: true
  attr :active, :boolean, default: false

  defp nav_item(assigns) do
    ~H"""
    <.link
      navigate={@path}
      class={[
        "flex flex-1 flex-col items-center justify-center gap-1 py-2 text-xs transition-colors",
        if(@active,
          do: "font-semibold text-primary",
          else: "font-medium opacity-60 hover:opacity-100"
        )
      ]}
    >
      <.icon name={@icon} class="h-6 w-6" />
      <span>{@label}</span>
    </.link>
    """
  end
end

