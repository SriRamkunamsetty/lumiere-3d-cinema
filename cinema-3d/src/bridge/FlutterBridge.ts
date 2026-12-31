import type { BridgeOutgoingEvent, FlutterIncomingMessage } from "../types";

declare global {
  interface Window {
    CinemaBridge?: {
      postMessage: (message: string) => void;
    };
    flutter_inappwebview?: {
      callHandler: (name: string, ...args: unknown[]) => Promise<unknown>;
    };
    __onFlutterMessage?: (raw: string | FlutterIncomingMessage) => void;
  }
}

export type IncomingHandler = (msg: FlutterIncomingMessage) => void;

export class FlutterBridge {
  private handlers = new Set<IncomingHandler>();

  constructor() {
    window.__onFlutterMessage = (raw) => {
      try {
        const msg: FlutterIncomingMessage =
          typeof raw === "string" ? JSON.parse(raw) : raw;
        if (msg && typeof msg.type === "string") {
          this.handlers.forEach((h) => h(msg));
        }
      } catch (err) {
        this.emit({ event: "onError", data: { code: "BRIDGE_PARSE_ERROR", message: String(err) } });
      }
    };

    window.addEventListener("message", (evt) => {
      const d = evt.data;
      if (d && typeof d === "object" && "type" in d) {
        window.__onFlutterMessage?.(d as FlutterIncomingMessage);
      }
    });
  }

  onMessage(handler: IncomingHandler): () => void {
    this.handlers.add(handler);
    return () => this.handlers.delete(handler);
  }

  emit(payload: BridgeOutgoingEvent): void {
    const serialized = JSON.stringify(payload);
    try {
      if (window.CinemaBridge?.postMessage) {
        window.CinemaBridge.postMessage(serialized);
        return;
      }
      if (window.flutter_inappwebview?.callHandler) {
        void window.flutter_inappwebview.callHandler("CinemaBridge", serialized);
        return;
      }
      if (window.parent && window.parent !== window) {
        window.parent.postMessage(payload, "*");
      }
    } catch {
      // Standalone browser preview mode; ignore missing native channel
    }
  }
}
