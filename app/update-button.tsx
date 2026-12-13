import { useEffect, useState } from "react";
import type { UpdateStatus } from "./electron-api";

/** Appears once an update has downloaded; hidden the rest of the time. */
export default function UpdateButton() {
  const [status, setStatus] = useState<UpdateStatus>({ ready: false });

  useEffect(() => {
    let active = true;
    // Status only ever moves from not ready to ready, so whichever of these
    // arrives last must not undo the other.
    const apply = (next: UpdateStatus) => {
      if (active) setStatus(current => (current.ready ? current : next));
    };
    void window.practiceAPI.getUpdateStatus().then(apply);
    const stopListening = window.practiceAPI.onUpdateStatus(apply);
    return () => {
      active = false;
      stopListening();
    };
  }, []);

  if (!status.ready) return null;

  return (
    <button
      className="update-button"
      type="button"
      onClick={() => void window.practiceAPI.installUpdate()}
    >
      {status.version ? `Update to v${status.version}` : "Install update"}
    </button>
  );
}
