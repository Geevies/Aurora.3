import { describe, expect, it } from 'bun:test';
import { drawerBounds } from './drawer';

describe('equipment drawer placement', () => {
  it('aligns with the map beside the rail and clears the center tile', () => {
    const map = { x: 989, y: 989 };
    expect(drawerBounds(map, map, 15, 15, { x: 62, y: 0 })).toEqual({
      left: 65,
      bottom: 986,
      width: 450,
      height: 610,
    });
  });

  it('uses the drawn map inside horizontal and vertical letterboxing', () => {
    const view = { x: 480, y: 480 };
    const square = drawerBounds(view, view, 15, 15)!;
    expect(drawerBounds({ x: 800, y: 480 }, view, 15, 15)).toEqual({
      ...square,
      left: square.left + 160,
    });
    expect(drawerBounds({ x: 480, y: 800 }, view, 15, 15)).toEqual({
      ...square,
      bottom: square.bottom + 160,
    });
  });

  it('fits below the sprite on a narrow, tall view', () => {
    const map = { x: 320, y: 600 };
    const drawer = drawerBounds(map, map, 10, 20)!;
    expect(drawer.width).toBeGreaterThan(map.x / 2);
    expect(drawer.bottom - drawer.height).toBeGreaterThanOrEqual(330);
    expect(drawer.bottom).toBeLessThan(map.y);
  });

  it('waits for the map control to acquire measurable bounds', () => {
    expect(drawerBounds({ x: 0, y: 0 }, { x: 0, y: 0 }, 15, 15)).toBeNull();
  });
});
