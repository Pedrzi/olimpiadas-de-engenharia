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

    const expiresAt = this.el.dataset.expiresAt;
    if (expiresAt) {
      const expiresMs = Date.parse(expiresAt);
      if (Number.isNaN(expiresMs)) return;

      this.runCountdown(() => Math.max(0, Math.ceil((expiresMs - Date.now()) / 1000)));
      return;
    }

    const startedAt = this.el.dataset.startedAt;
    if (!startedAt) return;

    const startMs = Date.parse(startedAt);
    if (Number.isNaN(startMs)) return;

    const rawDuration = this.el.dataset.durationSeconds;
    const durationSeconds = rawDuration ? Number.parseInt(rawDuration, 10) : null;
    const hasCountdown = Number.isFinite(durationSeconds) && durationSeconds > 0;

    if (hasCountdown) {
      this.runCountdown(() => {
        const elapsed = Math.max(0, Math.floor((Date.now() - startMs) / 1000));
        return Math.max(0, durationSeconds - elapsed);
      });
      return;
    }

    const tick = () => {
      const elapsed = Math.max(0, Math.floor((Date.now() - startMs) / 1000));
      this.el.textContent = formatElapsed(elapsed);
    };

    tick();
    this.intervalId = window.setInterval(tick, 1000);
  },

  runCountdown(getRemainingSeconds) {
    const expiredLabel = this.el.dataset.expiredLabel || "Expirado";

    const tick = () => {
      const remaining = getRemainingSeconds();

      if (remaining <= 0) {
        this.el.textContent = expiredLabel;
        this.el.dataset.state = "expired";
        this.el.classList.add("text-red-500");
        this.clearTimer();
        return true;
      }

      this.el.textContent = formatCountdown(remaining);
      this.el.classList.remove("text-red-500");

      if (remaining <= 120) {
        this.el.dataset.state = "warning";
      } else {
        this.el.dataset.state = "ok";
      }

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
