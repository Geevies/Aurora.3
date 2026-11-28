import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { focusMap } from '../../focus';

type Size = { x: number; y: number };
type Bounds = { left: number; bottom: number; width: number; height: number };

export function drawerBounds(
  map: Size,
  view: Size,
  columns: number,
  rows: number,
  origin: Size = { x: 0, y: 0 },
): Bounds | null {
  if (
    !(
      map?.x > 0 &&
      map?.y > 0 &&
      view?.x > 0 &&
      view?.y > 0 &&
      columns > 0 &&
      rows > 0
    )
  ) {
    return null;
  }
  const tileX = view.x / columns;
  const tileY = view.y / rows;
  const mapLeft = (map.x - view.x) / 2;
  const mapTop = (map.y - view.y) / 2;
  const left = Math.max(0, Math.ceil(mapLeft)) + 3;
  const bottom = Math.min(map.y, Math.floor(mapTop + view.y)) - 3;
  const top = Math.max(0, Math.ceil(mapTop)) + 3;
  // Use the nearer edge of the central tile, including on even-sized views.
  const centerLeft = mapLeft + (Math.ceil(columns / 2) - 1) * tileX;
  const centerBottom = mapTop + (Math.floor(rows / 2) + 1) * tileY;
  let width = Math.min(450, Math.floor(centerLeft) - left - 4);
  let height = Math.min(610, bottom - top);
  if (width < 190 && bottom - centerBottom > 120) {
    width = Math.min(
      450,
      Math.floor(Math.min(map.x, mapLeft + view.x)) - left - 4,
    );
    height = Math.min(height, bottom - Math.ceil(centerBottom) - 4);
  }
  return width > 0 && height > 0
    ? { left: left + origin.x, bottom: bottom + origin.y, width, height }
    : null;
}

export function useEquipmentDrawer(
  [columns, rows]: [number, number],
  folding: boolean,
) {
  const [bounds, setBounds] = useState<Bounds | null>(null);
  const currentHeight = useRef(0);
  useEffect(() => {
    let stopped = false;
    let timer: ReturnType<typeof setTimeout>;
    async function measure() {
      const map = await Byond.winget('mapwindow.map', [
        'pos',
        'size',
        'view-size',
      ]);
      if (stopped) return;
      const next = drawerBounds(
        map.size,
        map['view-size'],
        columns,
        rows,
        map.pos,
      );
      setBounds((prev) =>
        prev?.left === next?.left &&
        prev?.bottom === next?.bottom &&
        prev?.width === next?.width &&
        prev?.height === next?.height
          ? prev
          : next,
      );
      timer = setTimeout(measure, 250);
    }
    measure();
    return () => {
      stopped = true;
      clearTimeout(timer);
    };
  }, [columns, rows]);

  useLayoutEffect(() => {
    if (!bounds && !folding) {
      Byond.winset(Byond.windowId, { 'is-visible': false });
      return;
    }
    let timer: ReturnType<typeof setTimeout>;
    const from = currentHeight.current;
    const to = folding ? 0 : bounds!.height;
    const start = performance.now();
    const duration = window.matchMedia('(prefers-reduced-motion: reduce)')
      .matches
      ? 0
      : 180;
    function roll() {
      const t = duration
        ? Math.min(1, (performance.now() - start) / duration)
        : 1;
      const height = Math.round(to + (from - to) * (1 - t) ** 3);
      currentHeight.current = height;
      if (folding && (height === 0 || !bounds)) {
        Byond.winset(Byond.windowId, { 'is-visible': false });
        focusMap();
        Byond.sendMessage('close');
        return;
      }
      if (bounds) {
        const visibleHeight = Math.max(1, Math.min(height, bounds.height));
        Byond.winset(Byond.windowId, {
          pos: `${bounds.left},${bounds.bottom - visibleHeight}`,
          size: `${bounds.width}x${visibleHeight}`,
          'is-visible': true,
        });
      }
      if (height !== to) timer = setTimeout(roll, 16);
    }
    roll();
    return () => clearTimeout(timer);
  }, [bounds, folding]);
}
