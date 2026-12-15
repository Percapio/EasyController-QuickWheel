# Easy Controller - Quick Wheel

A companion to **[Easy Controller - Forever](https://github.com/moust4ki/EasyControllerWowForever)** for WoW Forever.
It changes nothing in Easy Controller's files.

## What it does

While a wheel that you aim with the **right stick** is open, **push the left stick and you keep walking**:

- a **Mini wheel: stick** (opened on its button, aimed with the right stick, let go to use);
- a **party spell's wheel** (Party/Healer);
- the **consumables**, **usable items** and **your own** wheels, when *Wheels › Opening* aims them with the right stick.

Standing still, nothing changes: the wheel holds the camera still while you aim, as Easy Controller does. While you
walk, the right stick also **turns the camera** as you aim. If the swing bothers you, lower the game's own camera
speed: **Options › Gamepad › Camera Yaw Speed** and **Camera Pitch Speed**.

What stays as it is: a wheel aimed with the **left** stick (Easy Controller's default for the big wheels) still stops
you, since the left stick is what aims it. The **Mini wheel: D-pad** already leaves both sticks free.

### Developer Settings Recommendation
Lower the vertical speed to a very low setting via console command:
```
/console GamePadCameraPitchSpeed 0.2
```

In EasyController, set your two most commonly used spells in the TOP-most / BOTTOM-most slots (the ones you will need most while moving).

Do light flicks up/down, and the screen won't move or move so little its not even noticeable.

## Install

Put this folder in `_forever_/Interface/AddOns/`, beside `EasyController`, and restart the game (a `/reload` doesn't
find a new addon). It needs Easy Controller, and was checked with Easy Controller 1.28.4.

## Commands

- `/ecqw`: what it found in Easy Controller, whether it is on, and how often it let the sticks go.
- `/ecqw walk on`, `/ecqw walk off`: keep walking on right-stick wheels, or not. On by default: installing it is the
  choice.

If an Easy Controller update changes the parts this addon relies on, it turns itself off, says so once in the chat,
and `/ecqw` names what is missing. Easy Controller then works exactly as it ships.

## How it works

While one of its wheels is open, Easy Controller's wheel takes the gamepad's sticks, so the character and the camera
hold still. The game only lets a frame take every stick or none (`EnableGamePadStick` has one switch), and a frame of
an addon can't hand one stick back: the game ignores what an addon's stick handler answers (measured in game: 908
answers of "give this stick back", and the character stood still).

So this addon follows the left stick. While a right-stick wheel is open and you push the left stick, it lets the
sticks go, as Easy Controller itself does for its D-pad wheels; when the left stick is back at rest, it takes them
back. It only ever lets go of a capture Easy Controller made, and only for wheels aimed with the right stick.

## For Easy Controller

The same inside Easy Controller's `ConsumableWheel.lua`, as a sketch in its own names. Returning `true` from the
`OnGamePadStick` handler for the movement stick looks like the natural fix, and it is how Blizzard's own wheels do it,
but it doesn't work from an addon: the game ignores the answer.

```lua
-- In the drawing frame's OnUpdate (and the hold's), for a wheel aimed with the camera stick:
-- let the sticks go while the movement stick is pushed, take them back at rest
local function followWalking(frame)
    local wheel = W.frame
    local wid = wheel:GetAttribute("wheel") or "c"
    local rightAims = isSmall(wid) or (not isDpad(wid)
        and wheel:GetAttribute("ck-stick") == wheel:GetAttribute("ck-pstick"))
    if not rightAims then return end
    local state = C_GamePad.GetDeviceMappedState()
    local stick = state and state.sticks and state.sticks[stickIndex("Movement", 1)]
    local length = stick and stick.len or 0
    if frame:IsGamePadStickEnabled() and length > 0.2 then
        frame:EnableGamePadStick(false)
    elseif not frame:IsGamePadStickEnabled() and length < 0.15 then
        frame:EnableGamePadStick(true)
    end
end
```

A setting for it would fit *Wheels › Opening*, off by default in Easy Controller itself. Making the stick wheels
react to a smaller push would also shorten the camera's swing; that part is Easy Controller's own aiming code.

## Limits

- While you walk, the right stick turns the camera as you aim: a frame takes every stick or none. Lower *Camera Yaw
  Speed* and *Camera Pitch Speed* in the game's options if the swing bothers you.
- Eating or drinking from a wheel while walking fails: the game refuses food on the move. Stand still for those.
- A stick wheel opened while a D-pad wheel is still open keeps no stick, so the camera turns while you aim: that is
  Easy Controller's behaviour, unchanged.
- When you start walking with a wheel open, the character may start a frame late: the addon notices the push on the
  next frame.

## Licence

The Artistic License 2.0: see `LICENSE`.
