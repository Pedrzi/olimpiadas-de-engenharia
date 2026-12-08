function formatElapsed(totalSeconds) {
  const hours = String(Math.floor(totalSeconds / 3600)).padStart(2, "0");
  const minutes = String(Math.floor((totalSeconds % 3600) / 60)).padStart(2, "0");
  const seconds = String(totalSeconds % 60).padStart(2, "0");
  return `${hours}:${minutes}:${seconds}`;
}

export const ToolTimer = {
  mounted() {
    this.startTimer();
  },

  updated() {
    this.startTimer();
  },

  startTimer() {
    this.clearTimer();
    const startedAt = this.el.dataset.startedAt;
    if (!startedAt) return;

    const startMs = Date.parse(startedAt);
    if (Number.isNaN(startMs)) return;

    const tick = () => {
      const elapsed = Math.max(0, Math.floor((Date.now() - startMs) / 1000));
      this.el.textContent = formatElapsed(elapsed);
    };

    tick();
    this.intervalId = window.setInterval(tick, 1000);
  },

  clearTimer() {
    if (this.intervalId) {
      window.clearInterval(this.intervalId);
      this.intervalId = null;
    }
  },

  destroyed() {
    this.clearTimer();
  },
};
