export const HeaderScroll = {
  mounted() {
    this.isOverHero = false;
    this.setupObserver();
  },

  updated() {
    const hero = document.getElementById("hero");
    if (hero !== this.hero) {
      this.setupObserver();
    } else {
      this.syncState();
    }
  },

  setupObserver() {
    this.observer?.disconnect();
    this.hero = document.getElementById("hero");

    if (!this.hero) {
      this.isOverHero = false;
      this.syncState();
      return;
    }

    this.isOverHero = this.hero.getBoundingClientRect().bottom > 0;
    this.syncState();

    this.observer = new IntersectionObserver(
      ([entry]) => {
        this.isOverHero = entry.isIntersecting;
        this.syncState();
      },
      { threshold: 0 }
    );

    this.observer.observe(this.hero);
  },

  syncState() {
    if (this.isOverHero) {
      this.el.dataset.overHero = "true";
    } else {
      delete this.el.dataset.overHero;
    }
  },

  destroyed() {
    this.observer?.disconnect();
  },
};
