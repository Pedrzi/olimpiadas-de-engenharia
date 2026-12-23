function formatElapsed(totalSeconds) {
  const hours = String(Math.floor(totalSeconds / 3600)).padStart(2, "0");
  const minutes = String(Math.floor((totalSeconds % 3600) / 60)).padStart(2, "0");
  const seconds = String(totalSeconds % 60).padStart(2, "0");
  return `${hours}:${minutes}:${seconds}`;
}

function formatCountdown(totalSeconds) {
  const minutes = String(Math.floor(totalSeconds / 60)).padStart(2, "0");
  const seconds = String(totalSeconds % 60).padStart(2, "0");
  return `${minutes}:${seconds}`;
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

    const rawDuration = this.el.dataset.durationSeconds;
    const durationSeconds = rawDuration ? Number.parseInt(rawDuration, 10) : null;
    const hasCountdown = Number.isFinite(durationSeconds) && durationSeconds > 0;

    const tick = () => {
      const elapsed = Math.max(0, Math.floor((Date.now() - startMs) / 1000));

      if (hasCountdown) {
        const remaining = Math.max(0, durationSeconds - elapsed);
        this.el.textContent = formatCountdown(remaining);

        if (remaining === 0) {
          this.el.dataset.state = "expired";
          this.clearTimer();
          return true;
        } else if (remaining <= 120) {
          this.el.dataset.state = "warning";
        } else {
          this.el.dataset.state = "ok";
        }
        return false;
      }

      this.el.textContent = formatElapsed(elapsed);
      return false;
    };

    const finished = tick();
    if (!finished) {
      this.intervalId = window.setInterval(tick, 1000);
    }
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
