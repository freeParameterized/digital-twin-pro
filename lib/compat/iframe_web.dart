import 'dart:html' as html;

bool runningInIframe() {
  try {
    return html.window.self != html.window.top;
  } catch (_) {
    return true;
  }
}
