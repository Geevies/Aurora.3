import { storage } from 'common/storage';
import { type MouseEvent, useEffect, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { type BooleanLike, classes } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';

type StoredItem = {
  ref: string;
  name: string;
  sprite: string | null;
  count: number;
  detail: string | null;
  container: BooleanLike;
  usage?: number;
};

type UsageUnit = 'space' | 'slot' | 'sheet';

type StorageData = {
  items: StoredItem[];
  capacity: string;
  usageUnit?: UsageUnit;
  held: string | null;
  heldRef: string | null;
  storeWarning?: string | null;
  itemAction?: string;
  initialOffset?: number;
};

const compactModeKey = 'item-storage-compact';
const maxUsageBoxes = 8;

function StorageUsage({ usage, unit }: { usage: number; unit: UsageUnit }) {
  const showCount = usage > maxUsageBoxes || !Number.isInteger(usage);
  const label = `${usage} ${unit}${unit === 'space' || usage === 1 ? '' : 's'} used`;

  return (
    <span
      className="ItemStorage__usage"
      role="img"
      aria-label={label}
      title={label}
    >
      {Array.from({ length: showCount ? 1 : usage }, (_, index) => (
        <span key={index} className="ItemStorage__usageBox" aria-hidden />
      ))}
      {showCount && <span aria-hidden>×{usage}</span>}
    </span>
  );
}

export function ItemStorage() {
  const { act, data } = useBackend<StorageData>();
  const { items, capacity, usageUnit, held, heldRef, itemAction, storeWarning } =
    data;
  const [compact, setCompact] = useState<boolean | null>(null);
  const canStore = !!held && !storeWarning;

  useEffect(() => {
    storage
      .get(compactModeKey)
      .then((saved) => setCompact((current) => current ?? (saved === true)))
      .catch((error) => console.warn('Could not load storage layout', error));
  }, []);

  function toggleCompact() {
    const next = !compact;
    setCompact(next);
    storage
      .set(compactModeKey, next)
      .catch((error) => console.warn('Could not save storage layout', error));
  }

  function storeHeldItem() {
    if (canStore) act('store', { heldRef });
  }

  function clickItem(item: StoredItem, event: MouseEvent<HTMLButtonElement>) {
    if (event.type === 'auxclick' && event.button !== 1) return;
    event.preventDefault();
    act('item', {
      item: item.ref,
      heldRef,
      middle: event.button === 1,
      right: event.button === 2,
      shift: event.shiftKey,
      alt: event.altKey,
      ctrl: event.ctrlKey,
    });
  }

  return (
    <Window
      width={390}
      height={330}
      initialOffset={data.initialOffset}
      buttons={
        <button
          type="button"
          className="ItemStorage__compactToggle"
          aria-label="Compact mode"
          aria-pressed={!!compact}
          title={compact ? 'Switch to grid' : 'Switch to compact list'}
          onClick={toggleCompact}
        >
          <Icon name="list" />
        </button>
      }
    >
      <Window.Content
        fitted
        className={classes(['ItemStorage', compact && 'ItemStorage--compact'])}
      >
        {!compact && (
          <div className="ItemStorage__header">
            <span>Capacity</span>
            <strong>{capacity}</strong>
          </div>
        )}
        <div
          className="ItemStorage__contents"
          data-can-store={canStore}
          onClick={(event) => {
            if (!(event.target as Element).closest('button')) storeHeldItem();
          }}
        >
          {items.length ? (
            <ul className="ItemStorage__list" aria-label="Stored items">
              {items.map((item) => (
                <li key={item.ref} data-container={!!item.container}>
                  <button
                    type="button"
                    className="ItemStorage__item"
                    title={itemAction ? `${itemAction} ${item.name}` : item.name}
                    onClick={(event) => clickItem(item, event)}
                    onAuxClick={(event) => clickItem(item, event)}
                    onContextMenu={(event) => clickItem(item, event)}
                  >
                    <span className="ItemStorage__well">
                      <span className="ItemStorage__sprite">
                        {item.sprite ? (
                          <img src={item.sprite} alt="" draggable={false} />
                        ) : (
                          <Icon name={item.container ? 'box' : 'cube'} />
                        )}
                      </span>
                      <span className="ItemStorage__quantities">
                        {item.detail && <span>{item.detail}</span>}
                        {item.count > 1 && <span>×{item.count}</span>}
                      </span>
                    </span>
                    <span className="ItemStorage__name">{item.name}</span>
                    {item.usage != null && item.usage > 0 && usageUnit && (
                      <StorageUsage usage={item.usage} unit={usageUnit} />
                    )}
                  </button>
                  {!!item.container && (
                    <button
                      type="button"
                      className="ItemStorage__open"
                      title={`Open ${item.name}`}
                      aria-label={`Open ${item.name}`}
                      onClick={() =>
                        act('item', { item: item.ref, heldRef, middle: true })
                      }
                    >
                      <Icon name="folder-open" />
                    </button>
                  )}
                </li>
              ))}
            </ul>
          ) : (
            <p className="ItemStorage__empty">
              <Icon name="box-open" /> {canStore ? 'Click to store' : 'Empty'}
            </p>
          )}
        </div>
        {storeWarning && (
          <p className="ItemStorage__storeWarning" role="status">
            {storeWarning}
          </p>
        )}
        {canStore && (
          <button
            type="button"
            className="ItemStorage__store"
            title={`Store ${held}`}
            onClick={storeHeldItem}
          >
            <Icon name="arrow-down" />
            <span className="ItemStorage__name">{held}</span>
            <strong>Store</strong>
          </button>
        )}
      </Window.Content>
    </Window>
  );
}
