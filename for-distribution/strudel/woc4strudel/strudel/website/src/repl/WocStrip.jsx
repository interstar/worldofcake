/*
WocStrip.jsx - the row of World of Cake tiles under the Strudel editor (wocstrudel).
Each world created in the code (gbloink('gb') etc.) gets a tile: its id and its
panel (WoC.Panel, drawn from the world's snapshot at the playhead while playing,
live when stopped). Hidden when the code has no worlds.
This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.
*/
import { useEffect, useRef, useState } from 'react';
import { onWocChange, wocWorlds, wocSaveStatesToCode } from './woc-core.mjs';

const HEIGHT_KEY = 'wocstrudel.stripHeight';
const HEADER = 24;
const MIN_HEIGHT = 140;

function loadHeight() {
  try {
    const v = Number(localStorage.getItem(HEIGHT_KEY));
    if (v >= MIN_HEIGHT) return v;
  } catch {
    // storage unavailable: use the default
  }
  return 320;
}

function saveHeight(v) {
  try {
    localStorage.setItem(HEIGHT_KEY, String(Math.round(v)));
  } catch {
    // not essential
  }
}

const APP_NAMES = { gbloink: 'Gbloink', kdiag: 'K-Diagram', timeslider: 'TimeSliders' };

export default function WocStrip() {
  const [worlds, setWorlds] = useState(() => wocWorlds());
  const [height, setHeight] = useState(loadHeight);
  const [saved, setSaved] = useState(false);
  useEffect(() => onWocChange(() => setWorlds(wocWorlds())), []);

  const startResize = (e) => {
    e.preventDefault();
    const startY = e.clientY, startHeight = height;
    const max = () => Math.max(MIN_HEIGHT, window.innerHeight - 160);
    const move = (ev) => setHeight(Math.min(max(), Math.max(MIN_HEIGHT, startHeight + startY - ev.clientY)));
    const up = (ev) => {
      window.removeEventListener('pointermove', move);
      window.removeEventListener('pointerup', up);
      saveHeight(Math.min(max(), Math.max(MIN_HEIGHT, startHeight + startY - ev.clientY)));
    };
    window.addEventListener('pointermove', move);
    window.addEventListener('pointerup', up);
  };

  const saveStates = () => {
    if (wocSaveStatesToCode()) {
      setSaved(true);
      setTimeout(() => setSaved(false), 1500);
    }
  };

  if (!worlds.length || !globalThis.WoC?.Panel) return null;
  const panelHeight = height - HEADER - 12;
  return (
    <div className="woc-strip flex-none flex flex-col border-t border-muted bg-lineHighlight text-foreground" style={{ height }}>
      <div
        className="h-[6px] flex-none cursor-row-resize hover:bg-muted"
        onPointerDown={startResize}
        title="Drag to resize the World of Cake strip"
      />
      <div className="flex grow gap-2 px-2 pb-2 overflow-x-auto overflow-y-hidden items-start">
        {worlds.map((w) => (
          <WocTile key={w.kind + ':' + w.id} world={w} height={panelHeight} />
        ))}
        <div className="flex-none flex flex-col justify-end h-full pb-1">
          <button
            className="text-xs px-2 py-1 rounded border border-muted hover:bg-background whitespace-nowrap"
            onClick={saveStates}
            title="Write each world's state into the code as // woc-state comments, so saved and shared code restores the worlds"
          >
            {saved ? 'States saved in code' : 'Save states in code'}
          </button>
        </div>
      </div>
    </div>
  );
}

function WocTile({ world, height }) {
  const ref = useRef(null);
  const [aspect, setAspect] = useState(1.75);
  useEffect(() => {
    const panel = new globalThis.WoC.Panel(ref.current, world.harness);
    setAspect(panel.panelWidth() / panel.panelHeight());
    let frame;
    const loop = () => {
      try {
        panel.draw(world.displaySnapshot());
      } catch (e) {
        console.error(`[woc] ${world.id}: drawing failed`, e);
        return;
      }
      frame = requestAnimationFrame(loop);
    };
    frame = requestAnimationFrame(loop);
    return () => {
      cancelAnimationFrame(frame);
      panel.destroy();
    };
  }, [world]);
  const width = Math.max(120, Math.round(height * aspect));
  return (
    <div className="flex-none flex flex-col" style={{ width }}>
      <div className="flex items-baseline gap-2 text-sm select-none" style={{ height: HEADER }}>
        <span className="font-bold font-mono">{world.id}</span>
        <span className="opacity-60">{APP_NAMES[world.kind] ?? world.kind}</span>
      </div>
      <div ref={ref} className="rounded overflow-hidden" style={{ width, height }} />
    </div>
  );
}
