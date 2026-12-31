# The Silent Ward

A first-person horror game that runs in the browser and installs to a phone home screen. One continuous wing of a closed hospital at night, played in landscape.

Play: https://ahmedsh3ban108.github.io/silent-ward/

## What it is

A short, atmospheric first-person horror chapter. No combat. The player has a camera with night vision, a torch, and a battery that runs out. Something walks the wing with them.

## How it plays

- Left thumb: movement stick. Right thumb: camera. Buttons for LIGHT, NV, CROUCH, JUMP, RUN, and a ROTATE control that flips the game between landscape and portrait.
- Night vision lifts the whole scene and reads as wearing a device. The torch throws a directional cone in front of the player. They are separate toggles and either can be on alone.
- One shared battery meter drains only while a tool is on. Night vision drains faster than the torch. At zero both die, with no degraded mode, until the player finds a battery cell on the floor of the wing.
- Sound is diegetic: footsteps, distant walking, breathing and heartbeat tied to stamina and fear, and a swell when the figure is near.

## The loop

1. Enter through the front door. The reception is dark.
2. Find the fuse and fit it to the board to bring the wing's power back.
3. Take the records key from the reception.
4. Walk the corridor. A lit RECORDS sign marks the destination.
5. Unlock the records office and read the file on the desk.

Nothing on screen tells the player what to do. The room, the signs and the doors carry the objective.

## The figure

He patrols real routes through the wing and cannot walk through walls. He hears by movement and light: running is loud, walking is quiet, standing still is nearly silent, and a lit torch makes the player easy to place. Inside a short range with line of sight he runs.

When the player is noticed, one short line says why: seen, light seen, or heard. If he catches the player, the screen cuts to black with the reason ("He saw you." / "The torch gave you away." / "He heard you running.") and the player restarts at the last checkpoint with carried items kept.

Chapter one has no chase sequence and no death loop beyond that single catch. The intent is dread and being found out, not action.

## Current state

Built and playable: movement and collision, camera and night vision, torch, battery economy, fuse and power chain, keys and doors, the records objective, the patrol and hearing system, checkpoints, the apparition, the audio bed, the installable app shell.

Still rough, known:
- The figure reads well at a distance in the beam but is crude up close.
- Some props still need auditing for placement.
- The reception is not yet a dressed reception (desk, chair, working computer).
- No camera room yet.

## What feedback would help

- Does the core loop (fuse, key, records) give enough reason to move, or does it feel like a checklist?
- Is the light and battery economy tense or annoying?
- Is the "you were caught because X" feedback enough to make being caught feel fair?
- What would make the first two minutes scarier without adding a chase?
