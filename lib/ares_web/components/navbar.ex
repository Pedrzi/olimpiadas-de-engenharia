defmodule AresWeb.Components.Navbar do
  @moduledoc """
  Navigation component with desktop links, staff shortcut, locale switcher, and user menu.
  """
  use Phoenix.Component
  use Gettext, backend: AresWeb.Gettext

  import AresWeb.CoreComponents

  alias Ares.Accounts.User
  alias Ares.Event

  @doc """
  Renders the top navigation header. Primary app links are hidden on mobile because
  `BottomNav` renders them at the bottom of the screen.
  """
  attr :user, :map, default: nil
  attr :locale, :string, default: "pt"
  attr :over_hero, :boolean, default: false

  def navbar(assigns) do
    ~H"""
    <header
      id="page-header"
      phx-hook="HeaderScroll"
      data-over-hero={@over_hero && "true"}
      class="group/header z-60 flex w-full max-w-[1600px] h-24 items-center justify-between page-px py-3 sm:py-4 text-foreground font-inter fixed top-0 left-1/2 -translate-x-1/2 bg-glass backdrop-blur-sm data-[over-hero=true]:bg-transparent data-[over-hero=true]:backdrop-blur-none data-[over-hero=true]:text-white transition-colors duration-300"
    >
      <.link class="flex items-center gap-2 sm:gap-4 hover:text-primary shrink-0" navigate="/">
        <img
          src="/images/brand/oe-logo.png"
          alt="Olimpíadas da Engenharia"
          class="h-10 sm:h-14 w-auto"
        />
      </.link>

      <div class="flex items-center gap-3 sm:gap-5">
        <nav aria-label={gettext("Navegação")}>
          <ul class="hidden md:flex items-center gap-4 lg:gap-6">
            <li>
              <.link
                class="hover:text-primary group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:hover:text-cyan-200 transition-colors"
                navigate={@user && "/app/equipa"}
                href="/app/equipa"
              >
                {gettext("Equipa")}
              </.link>
            </li>

            <li>
              <.link
                class="hover:text-primary group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:hover:text-cyan-200 transition-colors"
                navigate={@user && "/app/cronograma"}
                href="/app/cronograma"
              >
                {gettext("Cronograma")}
              </.link>
            </li>

            <li>
              <.link
                class="hover:text-primary group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:hover:text-cyan-200 transition-colors"
                navigate={@user && "/app/empresas"}
                href="/app/empresas"
              >
                {gettext("Dia do Emprego")}
              </.link>
            </li>

            <li>
              <.link
                class="hover:text-primary group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:hover:text-cyan-200 transition-colors"
                navigate={@user && "/app/ferramentas"}
                href="/app/ferramentas"
              >
                {gettext("Ferramentas")}
              </.link>
            </li>
          </ul>
        </nav>

        <.link
          :if={User.staff?(@user)}
          navigate="/staff"
          class="px-2.5 py-1 rounded-md border border-primary/30 text-primary text-xs sm:text-sm font-semibold hover:bg-primary/10 group-data-[over-hero=true]/header:border-white/50 group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:hover:bg-white/10 transition-colors shrink-0"
        >
          <span class="hidden sm:inline">{gettext("Painel Staff")}</span>
          <span class="sm:hidden">{gettext("Staff")}</span>
        </.link>

        <.locale_switcher locale={@locale} />

        <div class="relative shrink-0">
          <%= if @user do %>
            <button
              type="button"
              onclick="document.getElementById('profile-menu').classList.toggle('hidden')"
              class="w-9 h-9 sm:w-10 sm:h-10 cursor-pointer rounded-full bg-primary flex items-center justify-center text-primary-content font-semibold hover:shadow-lg transition-all"
              title={@user.name}
            >
              {String.first(@user.name)}
            </button>
            <div
              id="profile-menu"
              class="hidden absolute right-0 mt-2 w-48 bg-surface rounded-lg shadow-xl ring-1 ring-line z-50 profile-menu-dropdown"
            >
              <.link
                navigate="/app/profile"
                class="block px-4 py-2 text-foreground hover:bg-surface-hover rounded-t-lg transition-colors"
              >
                {gettext("Ver perfil")}
              </.link>

              <%= if User.staff?(@user) do %>
                <.link
                  navigate="/staff"
                  class="block px-4 py-2 text-foreground hover:bg-surface-hover transition-colors"
                >
                  {gettext("Painel Staff")}
                </.link>
              <% end %>

              <%= if User.admin?(@user) do %>
                <.link
                  navigate="/backoffice/dashboard"
                  class="block px-4 py-2 text-foreground hover:bg-surface-hover transition-colors"
                >
                  {gettext("Backoffice")}
                </.link>
              <% end %>

              <.link
                navigate="/users/settings"
                class="block px-4 py-2 text-foreground hover:bg-surface-hover transition-colors"
              >
                {gettext("Definições")}
              </.link>

              <.link href="/users/log-out" method="delete" class="block border-t border-line">
                <p class="w-full text-left px-4 py-2 text-foreground hover:bg-surface-hover rounded-b-lg transition-colors cursor-pointer">
                  {gettext("Terminar sessão")}
                </p>
              </.link>
            </div>
          <% else %>
            <%= if not Event.registrations_open?() do %>
              <.button
                variant="primary"
                class="btn-sm group-data-[over-hero=true]/header:bg-white group-data-[over-hero=true]/header:text-primary group-data-[over-hero=true]/header:border-white group-data-[over-hero=true]/header:hover:bg-white/90"
                href="/log-in"
                text={gettext("Iniciar sessão")}
                icon="hero-arrow-right"
                icon_position="right"
              />
            <% else %>
              <.button
                variant="primary"
                class="btn-sm group-data-[over-hero=true]/header:bg-white group-data-[over-hero=true]/header:text-primary group-data-[over-hero=true]/header:border-white group-data-[over-hero=true]/header:hover:bg-white/90"
                href="/register"
                text={gettext("Registar")}
                icon="hero-arrow-right"
                icon_position="right"
              />
            <% end %>
          <% end %>
        </div>
      </div>
    </header>
    """
  end

  attr :locale, :string, default: "pt"

  defp locale_switcher(assigns) do
    ~H"""
    <div
      class="flex items-center gap-1.5 text-sm font-semibold shrink-0"
      role="group"
      aria-label={gettext("Selecionar idioma")}
    >
      <a
        href="/locale/pt"
        aria-current={if @locale == "pt", do: "true"}
        class={[
          "transition-colors",
          if(@locale == "pt",
            do:
              "text-primary font-bold underline underline-offset-4 group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:decoration-cyan-300",
            else:
              "text-muted hover:text-foreground group-data-[over-hero=true]/header:text-white/70 group-data-[over-hero=true]/header:hover:text-white"
          )
        ]}
      >
        PT
      </a>
      <span
        class="text-line group-data-[over-hero=true]/header:text-white/40 select-none transition-colors"
        aria-hidden="true"
      >
        |
      </span>
      <a
        href="/locale/en"
        aria-current={if @locale == "en", do: "true"}
        class={[
          "transition-colors",
          if(@locale == "en",
            do:
              "text-primary font-bold underline underline-offset-4 group-data-[over-hero=true]/header:text-white group-data-[over-hero=true]/header:decoration-cyan-300",
            else:
              "text-muted hover:text-foreground group-data-[over-hero=true]/header:text-white/70 group-data-[over-hero=true]/header:hover:text-white"
          )
        ]}
      >
        EN
      </a>
    </div>
    """
  end
end
