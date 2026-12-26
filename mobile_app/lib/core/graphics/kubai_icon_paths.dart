// Copyright (c) 2026 Kubai087. Licensed under the Kubai Icons License.
// Generated from kubai-icons/styles/line (24x24 optical grid, stroke 2.0, line-duo).
// Do not edit by hand; regenerate via kubai-icons export pipeline.

class KubaiPathLayer {
  const KubaiPathLayer({
    required this.d,
    this.isAccent = false,
    this.isFilled = false,
    this.isStroked = true,
    this.evenOdd = false,
    this.buttCap = false,
  });

  final String d;
  final bool isAccent;
  final bool isFilled;
  final bool isStroked;
  final bool evenOdd;
  final bool buttCap;
}

class KubaiIconSpec {
  const KubaiIconSpec({
    required this.layers,
    this.slashCutD,
  });

  final List<KubaiPathLayer> layers;
  /// Optional diagonal slash clear-band path applied before the final slash layer.
  final String? slashCutD;
}

const Map<String, KubaiIconSpec> kKubaiLineIcons = {
  'check': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M4 11.785L9.617 17.402L20 5.998'),
    ],
  ),
  'chevron-left': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M14.5 6L8.5 12L14.5 18'),
    ],
  ),
  'chevron-right': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M9.5 18L15.5 12L9.5 6'),
    ],
  ),
  'clock': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M12 12L12 7', isAccent: true),
      KubaiPathLayer(d: 'M12 12L15.9 14.25', isAccent: true),
      KubaiPathLayer(d: 'M3 12A9 9 0 1 1 21 12A9 9 0 1 1 3 12Z'),
    ],
  ),
  'copy': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M4 8.05C4 6.378 4 5.318 4.659 4.659C5.318 4 6.378 4 8.05 4L10.95 4C12.622 4 13.682 4 14.341 4.659C15 5.318 15 6.378 15 8.05L15 10.95C15 12.622 15 13.682 14.341 14.341C13.682 15 12.622 15 10.95 15L8.05 15C6.378 15 5.318 15 4.659 14.341C4 13.682 4 12.622 4 10.95Z', isAccent: true),
      KubaiPathLayer(d: 'M9 13.05C9 11.378 9 10.318 9.659 9.659C10.318 9 11.378 9 13.05 9L15.95 9C17.622 9 18.682 9 19.341 9.659C20 10.318 20 11.378 20 13.05L20 15.95C20 17.622 20 18.682 19.341 19.341C18.682 20 17.622 20 15.95 20L13.05 20C11.378 20 10.318 20 9.659 19.341C9 18.682 9 17.622 9 15.95Z'),
    ],
  ),
  'door-open': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M7.75 12.5A0.75 0.75 0 1 1 9.25 12.5A0.75 0.75 0 1 1 7.75 12.5Z', isAccent: true, isFilled: true, isStroked: false),
      KubaiPathLayer(d: 'M12 3H16A3 3 0 0 1 19 6V21'),
      KubaiPathLayer(d: 'M3 21L21 21'),
      KubaiPathLayer(d: 'M10.258 3.373C10.977 3.219 11.406 3.127 11.703 3.367C12 3.608 12 4.046 12 4.781L12 19.807C12 20.299 12 20.586 11.801 20.736C11.602 20.886 11.326 20.808 10.853 20.672L6.306 19.373C5.767 19.219 5.403 19.115 5.202 18.848C5 18.581 5 18.203 5 17.642L5 5.955C5 5.354 5 4.955 5.222 4.68C5.445 4.405 5.836 4.321 6.423 4.195Z'),
    ],
  ),
  'eye-off': KubaiIconSpec(
    slashCutD: 'M5.119 3.881L20.119 18.881',
    layers: [
      KubaiPathLayer(d: 'M13.768 13.768A2.5 2.5 0 0 1 10.232 10.232', isAccent: true),
      KubaiPathLayer(d: 'M3 12A9.75 9.75 0 0 1 21 12A9.75 9.75 0 0 1 3 12Z'),
      KubaiPathLayer(d: 'M5.207 5.207L18.793 18.793'),
    ],
  ),
  'eye': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M9.5 12A2.5 2.5 0 1 1 14.5 12A2.5 2.5 0 1 1 9.5 12Z', isAccent: true),
      KubaiPathLayer(d: 'M3 12A9.75 9.75 0 0 1 21 12A9.75 9.75 0 0 1 3 12Z'),
    ],
  ),
  'history': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M12 12.375L12 8.125', isAccent: true),
      KubaiPathLayer(d: 'M12 12.375L15.312 14.287', isAccent: true),
      KubaiPathLayer(d: 'M4.764 10.369A7.75 7.75 0 1 1 6.77 17.855'),
      KubaiPathLayer(d: 'M3.518 7.098L4.764 10.369L8.035 9.123'),
    ],
  ),
  'home': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M10 20V17.25A2 2 0 0 1 14 17.25V20', isAccent: true),
      KubaiPathLayer(d: 'M9.964 5.036C10.804 4.196 11.337 3.663 12 3.663C12.663 3.663 13.196 4.196 14.036 5.036L18.879 9.879C19.556 10.556 20.012 11.012 19.808 11.506C19.603 12 18.959 12 18 12L18 12L18 15.95C18 17.622 18 18.682 17.341 19.341C16.682 20 15.622 20 13.95 20L10.05 20C8.378 20 7.318 20 6.659 19.341C6 18.682 6 17.622 6 15.95L6 12L6 12C5.041 12 4.397 12 4.192 11.506C3.988 11.012 4.444 10.556 5.121 9.879Z'),
    ],
  ),
  'key-round': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M9.5 9A5.5 5.5 0 1 1 20.5 9A5.5 5.5 0 1 1 9.5 9Z'),
      KubaiPathLayer(d: 'M14.15 8.25A1.6 1.6 0 1 1 17.35 8.25A1.6 1.6 0 1 1 14.15 8.25Z', isFilled: true, isStroked: false),
      KubaiPathLayer(d: 'M11.111 12.889L2.272 21.728M4.747 19.253L6.338 20.844M6.868 17.132L8.459 18.723'),
    ],
  ),
  'lock-open': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M12 14.9L12 17.175', isAccent: true),
      KubaiPathLayer(d: 'M8 11V7A4 4 0 0 1 16 7V8.3'),
      KubaiPathLayer(d: 'M5 16C5 14.171 5 12.757 5.879 11.879C6.757 11 8.171 11 10 11L14 11C15.829 11 17.243 11 18.121 11.879C19 12.757 19 14.171 19 16L19 16C19 17.829 19 19.243 18.121 20.121C17.243 21 15.829 21 14 21L10 21C8.171 21 6.757 21 5.879 20.121C5 19.243 5 17.829 5 16Z'),
    ],
  ),
  'lock': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M12 14.9L12 17.175', isAccent: true),
      KubaiPathLayer(d: 'M8 11V7A4 4 0 0 1 16 7V11'),
      KubaiPathLayer(d: 'M5 16C5 14.171 5 12.757 5.879 11.879C6.757 11 8.171 11 10 11L14 11C15.829 11 17.243 11 18.121 11.879C19 12.757 19 14.171 19 16L19 16C19 17.829 19 19.243 18.121 20.121C17.243 21 15.829 21 14 21L10 21C8.171 21 6.757 21 5.879 20.121C5 19.243 5 17.829 5 16Z'),
    ],
  ),
  'log-out': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M10 12L21 12M16 7L21 12L16 17', isAccent: true),
      KubaiPathLayer(d: 'M11 4H8A3 3 0 0 0 5 7V17A3 3 0 0 0 8 20H11'),
    ],
  ),
  'mail': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M20.121 5.879A8.807 8.807 0 0 1 3.879 5.879', isAccent: true),
      KubaiPathLayer(d: 'M3 10.4C3 8.171 3 6.757 3.879 5.879C4.757 5 6.171 5 8.4 5L15.6 5C17.829 5 19.243 5 20.121 5.879C21 6.757 21 8.171 21 10.4L21 13.6C21 15.829 21 17.243 20.121 18.121C19.243 19 17.829 19 15.6 19L8.4 19C6.171 19 4.757 19 3.879 18.121C3 17.243 3 15.829 3 13.6Z'),
    ],
  ),
  'rotate-cw': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M19.471 13.05A7.75 7.75 0 1 1 16.195 6.027'),
      KubaiPathLayer(d: 'M15.047 2.72L16.195 6.027L12.889 7.175'),
    ],
  ),
  'shield-check': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M8.75 11.5L11 13.75L15.25 9.5', isAccent: true),
      KubaiPathLayer(d: 'M5 6A3 3 0 0 1 8 3H16A3 3 0 0 1 19 6V11.5A9.946 9.946 0 0 1 12 21A9.946 9.946 0 0 1 5 11.5Z'),
    ],
  ),
  'shield-lock': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M10 11V9A2 2 0 0 1 14 9V11', isAccent: true),
      KubaiPathLayer(d: 'M10 11.9C10 11.528 10 11.293 10.146 11.146C10.293 11 10.528 11 10.9 11L13.1 11C13.472 11 13.707 11 13.854 11.146C14 11.293 14 11.528 14 11.9L14 13.1C14 13.472 14 13.707 13.854 13.854C13.707 14 13.472 14 13.1 14L10.9 14C10.528 14 10.293 14 10.146 13.854C10 13.707 10 13.472 10 13.1Z', isAccent: true),
      KubaiPathLayer(d: 'M5 6A3 3 0 0 1 8 3H16A3 3 0 0 1 19 6V11.5A9.946 9.946 0 0 1 12 21A9.946 9.946 0 0 1 5 11.5Z'),
    ],
  ),
  'shield': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M5 6A3 3 0 0 1 8 3H16A3 3 0 0 1 19 6V11.5A9.946 9.946 0 0 1 12 21A9.946 9.946 0 0 1 5 11.5Z'),
    ],
  ),
  'sliders': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M4 7L20 7', isAccent: true),
      KubaiPathLayer(d: 'M4 17L20 17', isAccent: true),
      KubaiPathLayer(d: 'M13.25 7A2.75 2.75 0 1 1 18.75 7A2.75 2.75 0 1 1 13.25 7Z'),
      KubaiPathLayer(d: 'M5.25 17A2.75 2.75 0 1 1 10.75 17A2.75 2.75 0 1 1 5.25 17Z'),
    ],
  ),
  'triangle-alert': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M12 7.5L12 10.8', isAccent: true),
      KubaiPathLayer(d: 'M10.4 14.9A1.6 1.6 0 1 1 13.6 14.9A1.6 1.6 0 1 1 10.4 14.9Z', isAccent: true, isFilled: true, isStroked: false),
      KubaiPathLayer(d: 'M8.126 7.142C9.725 4.436 10.573 3 12 3C13.427 3 14.275 4.436 15.874 7.142L18.869 12.211C20.525 15.013 21.391 16.478 20.671 17.739C19.952 19 18.25 19 14.995 19L9.005 19C5.75 19 4.048 19 3.329 17.739C2.609 16.478 3.475 15.013 5.131 12.211Z'),
    ],
  ),
  'users': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M14.15 7.6A2.6 2.6 0 1 1 19.35 7.6A2.6 2.6 0 1 1 14.15 7.6Z', isAccent: true),
      KubaiPathLayer(d: 'M14 18C14 16.343 15.343 15 17 15L18 15C19.657 15 21 16.343 21 18L21 18C21 18.552 20.552 19 20 19L15 19C14.448 19 14 18.552 14 18Z', isAccent: true),
      KubaiPathLayer(d: 'M5.25 8.25A3.25 3.25 0 1 1 11.75 8.25A3.25 3.25 0 1 1 5.25 8.25Z'),
      KubaiPathLayer(d: 'M3 18.2C3 16.433 4.433 15 6.2 15L10.8 15C12.567 15 14 16.433 14 18.2L14 18.2C14 18.642 13.642 19 13.2 19L3.8 19C3.358 19 3 18.642 3 18.2Z'),
    ],
  ),
  'wifi-off': KubaiIconSpec(
    slashCutD: 'M5.119 3.881L20.119 18.881',
    layers: [
      KubaiPathLayer(d: 'M10.24 19.85A1.76 1.76 0 1 1 13.76 19.85A1.76 1.76 0 1 1 10.24 19.85Z', isAccent: true, isFilled: true, isStroked: false),
      KubaiPathLayer(d: 'M8.86 15.831A5.1 5.1 0 0 1 15.14 15.831'),
      KubaiPathLayer(d: 'M5.843 11.97A10 10 0 0 1 18.157 11.97'),
      KubaiPathLayer(d: 'M2.827 8.109A14.9 14.9 0 0 1 21.173 8.109'),
      KubaiPathLayer(d: 'M5.207 5.207L18.793 18.793'),
    ],
  ),
  'wifi': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M10.24 19.85A1.76 1.76 0 1 1 13.76 19.85A1.76 1.76 0 1 1 10.24 19.85Z', isAccent: true, isFilled: true, isStroked: false),
      KubaiPathLayer(d: 'M8.86 15.831A5.1 5.1 0 0 1 15.14 15.831'),
      KubaiPathLayer(d: 'M5.843 11.97A10 10 0 0 1 18.157 11.97'),
      KubaiPathLayer(d: 'M2.827 8.109A14.9 14.9 0 0 1 21.173 8.109'),
    ],
  ),
  'wrench': KubaiIconSpec(
    layers: [
      KubaiPathLayer(d: 'M10.474 10.698L3.207 17.964A2 2 0 0 0 6.036 20.793L13.302 13.526'),
      KubaiPathLayer(d: 'M20.97 9.16A5.5 5.5 0 1 1 14.84 3.03'),
    ],
  ),
};
