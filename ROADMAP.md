# Rummage roadmap

## Current state

Rummage provides a shared view of bags and bank items in WoW: Forever. Version 1.30.0 shows a sale list on right-click so players can buy back one item at a time. That change passed offline tests; it has not been verified in-game.

## Next checks

- When a live test is available, use the [Forever checklist](docs/FOREVER-MANUAL-CHECKLIST.md) to verify single-item and bulk buyback with owned test items. Check that a failed or unavailable purchase does not remove the wrong entry.
- Check that bank and mail changes only appear as successful after the game confirms them. Include combat restrictions, controller navigation, and larger text.
- Keep the [existing plan verification record](docs/ROADMAP-VERIFICATION.md) and new build-specific results separate. Avoid adding more inventory actions before these checks.
