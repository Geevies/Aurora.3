// Most glyphs from Gerrit Halfmann's Pixelarticons, via @iconify-json/pixelarticons.
// https://github.com/halfmage/pixelarticons (MIT; see LICENSE.pixelarticons).
// The custom glyphs use the same 24 × 24 grid.
const glyphs = {
  hunger: [
    'M4 2h2v6h2V2h2v6h2V2h2v8h-2v2h-2v10H8V12H6v-2H4zm14 0h2v20h-2V12h-2V6h2z',
  ],
  thirst: [
    'M13 2h-2v2H9v4H7v4H5v6h2v2h2v2h6v-2h2v-2h2v-6h-2V8h-2V4h-2zm0 2v4h2v4h2v6h-2v2H9v-2H7v-6h2V8h2V4z',
  ],
  breathing: [
    'M2 7h10v2H2zm10-4h2v4h-2zM7 1h5v2H7zM2 11h18v2H2zm18-4h2v4h-2zm-4-2h4v2h-4zM2 17h12v-2H2zm12 2h2v-2h-2zm-5 2h5v-2H9z',
  ],
  toxins: [
    'M7 20h2v2H7zm4 0h2v2h-2zm4 0h2v2h-2zm-6-4h2v4H9zm4 0h2v4h-2zm-8-2h2v6H5zm12 0h2v6h-2z',
    'M3 14h4v2H3zM1 4h2v10H1zm20 0h2v10h-2zM3 2h18v2H3zm14 12h4v2h-4zM8 7h2v4H8zm6 0h2v4h-2z',
  ],
  pressure: [
    'M5 19H3v-2h2zm16 0h-2v-2h2zM3 17H1v-6h2zm11 0h-4v-4h1V5h2v8h1zm9 0h-2v-6h2zM5 11H3V9h2zm16 0h-2V9h2zM9 9H5V7h4zm10 0h-4V7h4z',
  ],
  temperature: [
    'M9 2h6v2H9zm0 18h6v2H9zm2-4h2v2h-2zM7 4h2v16H7zm8 0h2v16h-2z',
    'M5 16h4v2H5zM5 6h4v2H5zm0 5h4v2H5z',
  ],
  paralysis: [
    'M9 2h6v2H9zm0 8h6v2H9zm6-6h2v6h-2zM7 4h2v6H7zM4 18h2v4H4zm16 2h2v2h-2zM8 14h6v2H8zm-2 2h2v2H6zm10 0h2v2h-2zm2 2h2v2h-2zm2-2h2v2h-2zm-4 4h2v2h-2z',
  ],
  charge: [
    'M4 5h14v2H4zm0 12h14v2H4zM2 7h2v10H2zm16-2h2v14h-2zm2 4h2v6h-2zM6 9h2v6H6zm4 0h2v6h-2z',
  ],
  internals: [
    'M9 1h8v2h-3v3h-3V3H9z',
    'M9 5h7v2h2v2h2v11h-2v2H7v-2H5V9h2V7h2zM8 10v8h9v-8z',
    'M9 11h3v5H9zm1 1v3h1v-3zM13 11h3v3h-2v1h2v1h-3v-3h2v-1h-2z',
  ],
  lookUp: [
    'M11 20h2V4h-2zm2-12h2V6h-2zm2 2h2V8h-2zm2 2h2v-2h-2zm-6-4H9V6h2z',
    'M15 10H7V8h8zm2 2H5v-2h12z',
  ],
  eyesOpen: [
    'M16 20H8v-2h8zm-8-2H4v-2h4zm12 0h-4v-2h4zM4 16H2v-2h2zm10-6h-2v2h2zh2v4h-2v2h-4v-2H8v-4h2V8h4zm8 6h-2v-2h2zM2 14H0v-4h2zm22 0h-2v-4h2zM4 10H2V8h2zm18 0h-2V8h2zM8 8H4V6h4zm12 0h-4V6h4zm-4-2H8V4h8z',
  ],
  eyesClosed: [
    'M0 7h2v2H0zm4 4H2V9h2zm4 2v-2H4v2H2v2h2v-2zm8 0H8v2H6v2h2v-2h8v2h2v-2h-2zm4-2h-4v2h4v2h2v-2h-2zm2-2v2h-2V9zm0 0V7h2v2z',
  ],
  pullPunches: [
    'M6 5h2v6H6zm3-2h2v8H9zm3 0h2v8h-2zm3 2h2v6h-2zM4 9h2v4h12V9h2v7h-2v2h-2v4H8v-4H6v-2H4z',
  ],
  firstAid: [
    'M9 3h6v6h6v6h-6v6H9v-6H3V9h6z',
  ],
  push: [
    'M2 10h10V7h3v3h3v4h-3v3h-3v-3H2zM20 5h3v3h-3zm0 11h3v3h-3z',
  ],
  grip: [
    'M6 5h3v4h2V4h3v5h2V6h3v8h-2v4h-2v3H8v-3H6v-4H3v-3h4v2h2v-2H6z',
  ],
  walking: [
    'M11 2h4v4h-4zM9 8h6v6H9zM7 10h2v4H7zM15 10h4v2h-4zM9 14h2v4H9zM7 18h2v4H7zM13 14h2v4h-2zM15 18h2v2h-2zM17 20h2v2h-2z',
  ],
  running: [
    'M15 2h4v4h-4zM11 8h6v4h-6zM9 10h4v4H9zM5 8h6v2H5zM17 10h4v2h-4zM21 8h2v4h-2zM7 14h4v2H7zM3 16h4v2H3zM11 14h6v2h-6zM15 16h2v4h-2zM15 20h4v2h-4z',
  ],
};

export type HudIconName = keyof typeof glyphs;

export function HudIcon({ name }: { name: HudIconName }) {
  return (
    <svg
      className="HumanToolbar__pixelIcon"
      viewBox="0 0 24 24"
      fill="currentColor"
      shapeRendering="crispEdges"
      aria-hidden="true"
      focusable="false"
    >
      {glyphs[name].map((path) => (
        <path key={path} d={path} />
      ))}
    </svg>
  );
}
