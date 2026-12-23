import { Html5Qrcode } from "html5-qrcode";

export const QrScanner = {
  mounted() {
    this.readerEl = this.el.querySelector("[data-qr-reader]");
    this.startBtn = this.el.querySelector("[data-qr-start]");
    this.stopBtn = this.el.querySelector("[data-qr-stop]");
    this.errorEl = this.el.querySelector("[data-qr-error]");

    if (!this.readerEl) return;

    this.readerId = `${this.el.id}-reader`;
    this.readerEl.id = this.readerId;
    this.scanner = null;
    this.isRunning = false;
    this.isProcessing = false;

    this.onStartClick = () => this.startScanner();
    this.onStopClick = () => this.stopScanner();

    if (this.startBtn) this.startBtn.addEventListener("click", this.onStartClick);
    if (this.stopBtn) this.stopBtn.addEventListener("click", this.onStopClick);

    this.handleEvent("qr_scanner_reset", () => {
      this.isProcessing = false;
      this.hideError();
    });
  },

  async startScanner() {
    if (this.isRunning) return;
    this.hideError();
    this.isProcessing = false;

    try {
      this.readerEl.textContent = "";
      this.scanner = new Html5Qrcode(this.readerId);
      await this.scanner.start(
        { facingMode: "environment" },
        { fps: 10, qrbox: { width: 220, height: 220 } },
        (decodedText) => this.handleDecode(decodedText),
        () => {}
      );
      this.isRunning = true;
      this.toggleButtons(true);
    } catch (err) {
      this.isRunning = false;
      this.toggleButtons(false);
      this.showError(
        "Não foi possível aceder à câmara. Verifica as permissões do browser e garante que estás em HTTPS (ou usa o campo manual abaixo)."
      );
    }
  },

  async handleDecode(decodedText) {
    if (this.isProcessing) return;
    this.isProcessing = true;

    const eventName = this.el.dataset.event || "qr_scanned";
    const target = this.el.dataset.target;
    await this.stopScanner();
    if (target) {
      this.pushEventTo(target, eventName, { code: decodedText });
    } else {
      this.pushEvent(eventName, { code: decodedText });
    }
  },

  async stopScanner() {
    if (!this.scanner || !this.isRunning) {
      this.toggleButtons(false);
      return;
    }

    try {
      await this.scanner.stop();
      this.scanner.clear();
    } catch (_) {
      // Ignore cleanup errors when stream is already closed.
    } finally {
      this.isRunning = false;
      this.toggleButtons(false);
    }
  },

  toggleButtons(running) {
    if (this.startBtn) this.startBtn.classList.toggle("hidden", running);
    if (this.stopBtn) this.stopBtn.classList.toggle("hidden", !running);
  },

  showError(message) {
    if (!this.errorEl) return;
    this.errorEl.textContent = message;
    this.errorEl.classList.remove("hidden");
  },

  hideError() {
    if (!this.errorEl) return;
    this.errorEl.textContent = "";
    this.errorEl.classList.add("hidden");
  },

  destroyed() {
    if (this.startBtn) this.startBtn.removeEventListener("click", this.onStartClick);
    if (this.stopBtn) this.stopBtn.removeEventListener("click", this.onStopClick);
    this.stopScanner();
  },
};
