# Traffic & service interaction development checkpoint

## Traffic
- Main-route traffic now uses an open-road station coordinate, not wraparound distances. Cars stop at a buffered endpoint and recycle only when both endpoints are outside the player's visibility radius and entry clearance is available.
- Stable per-tick traffic snapshots, bumper gap / time-headway speed control, red and amber stop-line braking, visible brake lamps, and safe outer-left expressway travel with conservative pre-taper merges.
- Nearby agents reserve target lanes; forced overtaking through occupied lanes was removed. Density changes do not enable collision at uninitialized transforms or on top of the player. Traffic is pausable.
- Both signal approaches have pavement stop-line markings.

## Service & ownership
- Garage menu and roadside F use one transaction. Roadside interaction requires stopping (2 km/h maximum) at a nearby compatible station.
- Electric vehicles use chargers, combustion vehicles use fuel stations. Career energy costs are proportional to the amount added (CR 350 for a full empty-to-full refill), with CR 1,200 for repairs; already-full/already-serviced vehicles are not charged. Sandbox quick service stays free.
- Repair restores condition, tires and brakes without refilling energy. Costs, condition and energy are persisted through the existing customization/save system. The garage menu still offers quick service from anywhere by design for existing gameplay compatibility.

## Verification
Godot 4.8 Linux, real repository asset import completed without reported errors.
- Powertrain unit: 21 passed; integration: 26 passed; cockpit: 33 passed; road network: 67 passed.
- Traffic focused integration: 21 checks, 0 failures.
- Service transaction fixture: 18 checks, 0 failures.
- Full-scene regression at the traffic checkpoint: SCENE_VALIDATION_PASS, exit 0; includes 33 catalog vehicles, 52 vehicle switches, save/restart recovery, road collision, driving, modes, traffic, and navigation. The service fixture substitutes the save call (no user save file is touched) and verifies saved customization state; it does not replace a full menu/visual test.

## Still outstanding
Traffic is limited to the existing main route, not fully routed on the extended street network. Signal phases govern the main route, not cross-traffic. Highway junction topology, physical service station access and positioning, detailed damage visuals, more audio work, further world population and new missions remain future development. No Windows export or GTX 1650 graphical/performance verification has been performed in this environment. The existing executable is still the older build.

## Audio continuation
- Original procedural audio now advances envelopes and oscillators on the sample clock rather than the render frame clock. Independent horn and motor phases, smoothed RPM/load/speed, harmonic engine model with high-frequency harmonic cutoff, turbo only on boosted definitions, shift dip, quieter unloaded EVs, wet/gravel/skid layers, indicator relay pulses, and cabin low-pass filtering.
- `res://tests/run_audio_validation.gd`: 14 checks, zero failures, including deterministic sample-clock phase, EV idle/load, ignition-off silence, isolated horn oscillator, bounded samples, and shift response. Audio synthesis is exercised directly; subjective listening and target-hardware audio latency remain unverified. These sounds are not recordings of real vehicle models.

## Latest verification
After the service changes, the full-scene regression ran again to exit 0 with SCENE_VALIDATION_PASS (no reported script errors). Following the audio changes, all seven focused suites were rerun and passed (200 named checks total), and a clean-user-data headless startup of the latest source completed with exit 0. The full-scene regression does not exercise hardware audio playback. Windows export templates are not installed in the Linux environment, so the pre-existing Windows executable was intentionally not overwritten.
