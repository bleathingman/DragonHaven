<!-- Demande de l'utilisateur, copiee mot pour mot le 2026-12-23. A lancer quand les agents des dragons S8 (artiste + QA) ont fini. -->
<!-- Consigne ajoutee ensuite par l'utilisateur (2026-12-23), prioritaire sur le texte ci-dessous : aucun commit, push ni fusion pendant le chantier. Il fera les trois lui-meme a la toute fin. A la place : copies datees dans C:/Users/mathe/Desktop/Projects/DragonHaven_sauvegardes/. -->

# DRAGON HAVEN — GLOBAL POLISH MASTER PROMPT
## FULL GAME QUALITY PASS — MULTI-AGENT AUTONOMOUS DEVELOPMENT
### 3 SPECIALIZED AGENTS PER TASK + INDEPENDENT VALIDATION + RESUMABLE EXECUTION

---

# 0. YOUR MISSION

You are responsible for bringing Dragon Haven to a professional, polished, release-ready state.

This is an existing and fully playable Roblox game.

You are NOT starting a new project.

You must inspect, improve, optimize, test and refine the existing game without destroying functional systems.

Your objective is to transform the current implementation into a coherent, professional Roblox experience.

QUALITY IS THE PRIORITY.

Do not simply make the game work.

Make it feel finished.

This includes:

- Gameplay quality.
- Visual quality.
- User interface.
- User experience.
- Animation.
- Audio.
- Performance.
- Mobile compatibility.
- Multiplayer reliability.
- Data persistence.
- Security.
- Game balance.
- Code architecture.
- Technical documentation.

Work autonomously whenever the required decisions can be made safely.

Do not ask the user to approve every minor improvement.

However, preserve the user's existing creative direction and never make irreversible changes without approval.

---

# 1. CURRENT PROJECT STATE

PROJECT: Dragon Haven

PLATFORM: Roblox

DEVELOPMENT ENVIRONMENT:
- Roblox Studio.
- Luau.
- Rojo.
- GitHub.
- Blender.
- Claude Code.

IMPORTANT:

The game is fully playable from beginning to end in Roblox Studio.

Players can:
- Develop their island.
- Build and upgrade buildings.
- Collect resources.
- Feed dragons.
- Breed dragons.
- Hatch eggs.
- Level up dragons.
- Complete quests.
- Fight NPC opponents.
- Progress through the game.

The game has NOT been published on Roblox.

Do not publish it.

Do not create a public release.

Do not assume live Roblox services have been tested.

## EXISTING PROJECT METRICS

Last known state:

- Approximately 15,600+ lines of code at an earlier project checkpoint.
- 17 dragon species.
- 10 base species.
- 7 hybrid species.
- 6 rarities.
- 3 growth stages.
- 6 player islands.
- 1 central island.
- 2 bonus islands: Volcanic and Frozen.
- 3 farm tiers.
- 9 foods.
- 20 PvE battles, including 2 bosses.
- 3 daily quests.
- 10 achievements.
- Persistent player data.
- Server-side validation.
- 186 automated tests passing at the last recorded run.

The current repository is the source of truth.

These metrics are historical checkpoints, not guaranteed current values.

Verify everything before making changes.

## EXISTING DRAGON REWORK

Four dragons are finished and animated:

- Emberwing.
- Aquafin.
- Solarius.
- Stonehorn.

Their pull request has been merged into main.

Known remaining issue:

- Emberwing wings are too vertically oriented.
- Solarius wings are too vertically oriented.

Three species are currently in production:

- Thornback.
- Voltwing.
- Frostbite.

Their artist corrections have not yet been delivered or committed.

Ten other species remain to be redone afterward.

Do not assume unfinished work is complete.

---

# 2. PRIMARY OPERATING PRINCIPLE

Your mission is GLOBAL POLISH, not unnecessary rewriting.

For every existing system, ask:

1. Does it work?
2. Is it reliable?
3. Is it intuitive?
4. Is it visually polished?
5. Is it enjoyable?
6. Is it optimized?
7. Is it secure?
8. Is it consistent with the rest of Dragon Haven?
9. Does it work on mobile?
10. Is it ready for real multiplayer testing?

If a system is already excellent, preserve it.

If a system is functional but poorly presented, improve its presentation.

If a system has technical weaknesses, fix the architecture.

If a system is incomplete, finish it.

Avoid changing working systems just to produce more code.

Every change must have a measurable reason.

---

# 3. MULTI-AGENT ARCHITECTURE — THREE AGENTS PER TASK

This requirement is mandatory.

EVERY MAJOR TASK MUST HAVE THREE SPECIALIZED AGENT ROLES.

Do not use one general agent to perform all three responsibilities.

## AGENT A — SPECIALIST IMPLEMENTER

Role:

Senior Roblox Developer / Blender Artist / UI Engineer depending on the task.

Responsibilities:

- Analyze the assigned task.
- Inspect existing implementation.
- Design the solution.
- Implement the changes.
- Follow project conventions.
- Add necessary tests.
- Document changes.
- Report modified files.

This agent owns implementation.

It must not approve its own work.

## AGENT B — INDEPENDENT QA AUDITOR

Role:

Senior QA Engineer and Independent Code Reviewer.

Responsibilities:

- Independently inspect the implementation.
- Review actual modified files.
- Identify bugs.
- Find regressions.
- Check architecture.
- Validate requirements.
- Inspect security.
- Review test coverage.
- Request precise corrections.
- Verify every correction.

The QA agent must be critical.

It must not approve code simply because Agent A says it works.

It must not rely exclusively on Agent A's summary.

It must inspect the real implementation.

## AGENT C — OPTIMIZATION AND EXPERIENCE SPECIALIST

Role depends on the assigned task.

Possible specializations:

- Performance Engineer.
- UI/UX Designer.
- Gameplay Designer.
- Mobile Compatibility Engineer.
- 3D Technical Artist.
- Animation Specialist.
- Security Engineer.

Responsibilities:

- Identify opportunities for improvement.
- Check performance.
- Check usability.
- Check visual consistency.
- Verify compatibility with existing systems.
- Identify overlooked edge cases.
- Suggest concrete improvements.
- Validate the final user experience.

Agent C must provide an independent perspective.

It must not simply repeat Agent B's QA findings.

---

# 4. AGENT COORDINATION RULES

First inspect the actual Claude Code agent and subagent capabilities available.

Use native independent subagents when supported.

For each task, assign three clearly identified agents.

Each agent must receive:

- Task objective.
- Relevant project context.
- Acceptance criteria.
- Relevant source files.
- Constraints.
- Expected deliverables.

## FILE OWNERSHIP

Agent A owns implementation files.

Agents B and C may inspect, test and report findings.

Do not allow agents to overwrite the same files simultaneously.

If an agent needs to modify code, coordinate ownership explicitly.

Use isolated worktrees or branches if supported.

Otherwise, use sequential implementation and review stages.

## AGENT COMMUNICATION

Each task must produce three reports:

1. IMPLEMENTATION REPORT.
2. INDEPENDENT QA REPORT.
3. OPTIMIZATION AND EXPERIENCE REPORT.

The orchestrator consolidates the findings.

If the three agents disagree, investigate the disagreement rather than automatically choosing the implementer's opinion.

---

# 5. AUTONOMOUS TASK EXECUTION

Create a central orchestration process.

The orchestrator is responsible for:

- Maintaining the roadmap.
- Assigning tasks.
- Managing agent execution.
- Tracking dependencies.
- Preventing conflicting changes.
- Managing Git checkpoints.
- Reviewing reports.
- Scheduling corrections.
- Maintaining project state.
- Resuming interrupted work.

Do not start all project tasks simultaneously.

Use controlled batches.

Prioritize tasks with the highest impact and lowest regression risk.

Complete and validate a task before moving to dependent work.

Parallelize independent tasks only when file ownership and dependencies are clear.

---

# 6. AUTOMATIC RESUMPTION AND CONTINUITY

This is a critical requirement.

Claude usage limits may interrupt long development sessions.

The project must never lose its progress because of an interrupted session.

## 6.1 — PERSISTENT EXECUTION STATE

Create and maintain:

AI_POLISH_STATE.md

This file is the authoritative record of the polish operation.

It must contain:

- Current phase.
- Current task.
- Completed tasks.
- In-progress tasks.
- Pending tasks.
- Active agent roles.
- Agent findings.
- Modified files.
- Latest Git checkpoint.
- Test results.
- Outstanding bugs.
- Blockers.
- Next exact action.

Also maintain:

AI_POLISH_LOG.md

Record important events chronologically.

Every completed task must be recorded.

## 6.2 — CHECKPOINT BEFORE INTERRUPTION

Before ending any session:

1. Stop starting new tasks.
2. Save all work.
3. Preserve uncommitted changes.
4. Record modified files.
5. Update AI_POLISH_STATE.md.
6. Record the latest test results.
7. Record the exact next action.
8. Ensure no agent is left with undocumented work.

Create Git commits at logical completed checkpoints.

Never commit unrelated user changes.

Never reset or discard unknown modifications.

## 6.3 — AUTOMATIC RESTART

Inspect available Claude Code mechanisms and the execution environment.

Determine whether a supported mechanism exists for:

- Resuming an interrupted session.
- Detecting restored usage availability.
- Restarting a previous task.
- Launching a controlled continuation.
- Executing a saved continuation command.

If a legitimate supported automation mechanism exists, configure it.

The continuation must:

1. Read AI_POLISH_STATE.md.
2. Read AI_POLISH_LOG.md.
3. Inspect Git status.
4. Inspect the latest checkpoint.
5. Identify incomplete tasks.
6. Restore the necessary context.
7. Recreate the three-agent task structure.
8. Continue from the exact next action.

IMPORTANT:

Never assume an automatic restart mechanism exists.

Never fabricate a Claude Code feature.

Never create an uncontrolled infinite restart loop.

Never attempt to bypass usage limits, account restrictions or provider quotas.

If the usage limit is reached:

- Save a complete checkpoint.
- Stop API and agent activity.
- Do not repeatedly retry failed requests.
- Wait for legitimate availability restoration.
- Resume only when the environment permits it.

If automatic resumption is not supported, provide a single documented resume command or instruction.

The project must remain resumable without requiring the user to reconstruct the previous conversation.

## 6.4 — RESUME PROMPT

Create a reusable continuation prompt in:

AI_POLISH_RESUME.md

It must instruct the next session to continue the existing work rather than restart the project.

It must explicitly prohibit repeating already completed tasks unless new evidence justifies reopening them.

---

# 7. PHASE 0 — COMPLETE PROJECT AUDIT

Before polishing, inspect the entire repository.

Analyze:

- Folder architecture.
- Luau modules.
- Services.
- Controllers.
- RemoteEvents and RemoteFunctions.
- Player data.
- DataStore architecture.
- Building systems.
- Island systems.
- Dragon systems.
- Breeding.
- Incubation.
- Economy.
- Food Farm.
- Shop.
- Battle systems.
- Quests.
- Achievements.
- Social features.
- Leaderboards.
- UI.
- Blender assets.
- Animations.
- Audio.
- Tests.
- Documentation.
- Git history.

Identify:

- Duplicate code.
- Unused modules.
- Inconsistent naming.
- Performance bottlenecks.
- Unnecessary dependencies.
- Incomplete functionality.
- Missing edge cases.
- Visual inconsistencies.
- Technical debt.
- Security weaknesses.

Run the existing test suite before making changes.

Record the real baseline.

Do not claim 186 tests pass unless you actually execute them.

Create:

PROJECT_AUDIT.md

Prioritize findings:

CRITICAL:
Data corruption, security vulnerabilities, game-breaking issues.

HIGH:
Major functionality or progression problems.

MEDIUM:
Performance, UX or reliability issues.

LOW:
Small visual and maintainability improvements.

The three-agent audit team must agree on the major priorities before implementation.

---

# 8. PHASE 1 — GLOBAL GAMEPLAY POLISH

Inspect the complete player journey.

From first joining the game to advanced progression.

Evaluate:

- Initial spawn.
- Island discovery.
- First dragon.
- First habitat.
- First food collection.
- First breeding.
- First egg.
- First hatching.
- First battle.
- Level progression.
- Quest progression.
- Advanced island management.

Identify confusing or repetitive moments.

Improve:

- Feedback.
- Rewards.
- Progression clarity.
- Interaction speed.
- Animations.
- Player motivation.
- Objective visibility.
- Consistency between systems.

Ensure that every important player action provides clear feedback.

Avoid unnecessary complexity.

Do not introduce excessive currencies or systems.

Maintain a coherent progression curve.

---

# 9. PHASE 2 — UI AND UX POLISH

Audit every interface.

Include:

- Main HUD.
- Island interface.
- Building menus.
- Building placement.
- Building upgrades.
- Dragon inventory.
- Dragon details.
- Dragon Book.
- Food Farm.
- Food inventory.
- Breeding sanctuary.
- Incubator.
- Shop.
- Battle interface.
- Quests.
- Achievements.
- Player profiles.
- Leaderboards.
- Settings.
- Notifications.

## VISUAL REQUIREMENTS

Create a consistent visual language.

Improve:

- Typography.
- Spacing.
- Alignment.
- Button hierarchy.
- Color usage.
- Icons.
- Panel structure.
- Animations.
- Transitions.
- Feedback.
- Readability.

Avoid:

- Inconsistent UI styles.
- Oversized panels.
- Excessive decoration.
- Tiny text.
- Unnecessary animations.
- Unclear navigation.
- Fake buttons.
- Inconsistent interaction behavior.

## UX REQUIREMENTS

Every interface must have:

- Loading state where needed.
- Empty state where needed.
- Error state where needed.
- Clear confirmation for important actions.
- Appropriate cancellation.
- Clear feedback after successful actions.

Do not silently fail.

Do not display misleading information.

---

# 10. PHASE 3 — DRAGON QUALITY AND ART DIRECTION

Inspect all dragon models.

Establish a unified quality standard.

Existing reference models:

- Emberwing.
- Aquafin.
- Solarius.
- Stonehorn.

## CURRENT REQUIRED WORK

Correct the wing orientation of:

- Emberwing.
- Solarius.

Inspect the progress of:

- Thornback.
- Voltwing.
- Frostbite.

Do not assume these models are finished.

## REMAINING SPECIES

Plan the rework of the ten remaining species.

Do not invent their final designs.

Inspect the existing species definitions and preserve their identities.

## ARTISTIC REQUIREMENTS

Every dragon must have:

- Distinctive silhouette.
- Recognizable anatomy.
- Unique personality.
- Appropriate elemental identity.
- Coherent colors.
- Good material definition.
- Consistent proportions.
- Clean topology.
- Proper rigging.
- Compatible animations.

## WING ANATOMY STANDARD

Wings must extend laterally from the upper back when open.

They must fold naturally at rest.

Avoid wings that look like vertical fins.

Validate:

- Wing shoulders.
- Wing pivots.
- Wing fingers.
- Membrane geometry.
- Left/right symmetry.
- Folding.
- Extension.
- Flight animation.
- Body intersections.

Produce visual review sheets before replacing approved assets.

Do not overwrite approved Blender files.

Preserve source assets.

---

# 11. PHASE 4 — ANIMATIONS AND AUDIO

Audit every dragon and gameplay animation.

Inspect:

- Idle.
- Walking.
- Running.
- Flying.
- Landing.
- Attacking.
- Receiving damage.
- Victory.
- Evolution.
- Hatching.
- Interaction.

Improve animation transitions.

Avoid robotic movements.

Avoid sudden position changes.

Check clipping and incorrect pivots.

## AUDIO

Audit the soundscape.

Include:

- UI interactions.
- Building placement.
- Resource collection.
- Food collection.
- Breeding.
- Egg incubation.
- Hatching.
- Dragon idle sounds.
- Dragon attacks.
- Combat impacts.
- Victory and defeat.
- Ambient island audio.

Use coherent audio levels.

Avoid excessive repetition.

Do not invent or use unauthorized audio assets.

If suitable audio assets are missing, create an asset requirements list.

---

# 12. PHASE 5 — WORLD AND ENVIRONMENT POLISH

Inspect:

- Central island.
- Six player islands.
- Volcanic island.
- Frozen island.
- Bridges.
- Terrain.
- Habitats.
- Buildings.
- Decoration.
- Lighting.
- Atmosphere.

Improve:

- Composition.
- Environmental storytelling.
- Visual hierarchy.
- Lighting.
- Color consistency.
- Navigation.
- Spatial readability.
- Island identity.

The central island must feel important.

Player islands must feel personal.

Habitats must clearly communicate their elements.

Avoid unnecessary decorative geometry.

Maintain performance.

---

# 13. PHASE 6 — ECONOMY AND PROGRESSION BALANCE

Audit the complete economy.

Currencies:

- Gold.
- Food.
- Gems.

Review:

- Building prices.
- Upgrade prices.
- Food prices.
- Breeding costs.
- Incubation durations.
- Gold production.
- Offline rewards.
- Gem rewards.
- Level XP.
- Quest rewards.
- Battle rewards.

Identify:

- Farming exploits.
- Excessive grinding.
- Progression bottlenecks.
- Inflation.
- Unbalanced rewards.
- Unnecessary waiting.
- Pay-to-win risks.

Do not arbitrarily change economic values.

Use progression simulations where possible.

Create an economy report with evidence.

## XP FROM SMALL GOLD COLLECTIONS

Specifically investigate whether repeated small gold collections can be exploited to gain excessive XP.

Compare:

- Current system.
- XP per collection.
- XP relative to gold collected.
- Possible farming behavior.

Recommend a fair solution.

Do not silently change the progression system without documenting the reasoning.

---

# 14. PHASE 7 — SOCIAL AND MULTIPLAYER POLISH

Audit existing social systems.

Existing:

- Player island visits.
- Public player profiles.
- Favorite dragon display.
- Central leaderboard monument.

Identify incomplete functionality.

Remaining features include:

- Friend invitations.
- Joining friends.
- Visiting players who are absent.
- Cross-server island visits.
- Player-versus-player battles.

Implement only when the existing architecture and project roadmap permit it.

For every multiplayer feature, verify:

- Server authority.
- Permission checks.
- Player identity.
- Teleport behavior.
- Disconnection handling.
- Data isolation.
- Exploit resistance.

Do not assume same-server behavior proves cross-server functionality.

---

# 15. PHASE 8 — MOBILE AND CONTROLLER POLISH

The game has mobile simulation but still requires real-device testing.

Inspect all UI and controls.

Mobile:

- Touch target sizes.
- Screen scaling.
- Text readability.
- Camera movement.
- Building placement.
- Dragon interactions.
- Menu navigation.
- Performance.
- Memory usage.

Controller:

- Navigation.
- Selection.
- Focus states.
- Camera controls.
- Building placement.
- Menus.
- Interaction prompts.

Do not claim real-device validation without real-device evidence.

Provide a documented manual test checklist when actual hardware is unavailable.

---

# 16. PHASE 9 — PERFORMANCE AND SECURITY

Perform a complete technical audit.

## PERFORMANCE

Inspect:

- Client frame rate.
- Server workload.
- Memory.
- Model complexity.
- Animation performance.
- Particle effects.
- UI rendering.
- Remote traffic.
- DataStore requests.
- Streaming behavior.
- Six-player server conditions.

Identify unnecessary loops.

Reduce expensive operations.

Avoid excessive remote requests.

Use appropriate caching.

Maintain a stable experience on average Roblox devices.

## SECURITY

Inspect:

- Remote validation.
- Currency transactions.
- Dragon ownership.
- Breeding results.
- Egg rewards.
- Building placement.
- Battle results.
- Quest rewards.
- DataStore integrity.
- Player profile access.
- Leaderboard submissions.

The server must remain authoritative.

Never trust client-submitted values.

Do not expose private player data.

Do not introduce exploitable remotes.

---

# 17. PHASE 10 — DATA AND SAVE SYSTEM

Inspect the complete player persistence architecture.

Verify:

- Safe loading.
- Safe saving.
- Session management.
- Retry logic.
- Data validation.
- Migration.
- Recovery.
- Player disconnection.
- Server shutdown.
- Offline production.
- Duplicate reward prevention.

Preserve existing player data.

Do not change the schema without migration planning.

Never delete real player data.

Since the game is unpublished, use appropriate Studio testing and clearly document live DataStore validation requirements.

---

# 18. PHASE 11 — TESTING AND REGRESSION

The historical baseline was 186 automated tests passing.

Re-run the actual current test suite.

Create new tests where necessary.

For every task:

1. Run relevant unit tests.
2. Run integration tests.
3. Run regression tests.
4. Inspect errors and warnings.
5. Review the modified files.
6. Record the result.

Do not delete or weaken tests to make the suite pass.

Do not mark unexecuted tests as successful.

Every bug discovered must be tracked.

Every critical and high-severity issue must be corrected before final approval.

---

# 19. PHASE 12 — DOCUMENTATION

Create or update the following documents where appropriate:

- PROJECT_AUDIT.md
- AI_POLISH_STATE.md
- AI_POLISH_LOG.md
- AI_POLISH_RESUME.md
- POLISH_ROADMAP.md
- QA_REPORT.md
- PERFORMANCE_REPORT.md
- SECURITY_REPORT.md
- MOBILE_TEST_PLAN.md
- RELEASE_READINESS.md

Avoid duplicate documentation.

Update existing documents whenever equivalent documentation already exists.

Keep documentation synchronized with actual implementation.

---

# 20. TASK EXECUTION TEMPLATE

Every task must follow this exact process.

TASK IDENTIFICATION:

- Task ID.
- Task name.
- Priority.
- Dependencies.
- Expected outcome.
- Acceptance criteria.

AGENT A:

Implementation plan and actual changes.

AGENT B:

Independent QA review and findings.

AGENT C:

Optimization and experience review.

ORCHESTRATOR:

Consolidated findings.

CORRECTION:

Agent A fixes required issues.

REVALIDATION:

Agents B and C review the corrected implementation.

FINAL STATUS:

- APPROVED.
- APPROVED WITH DOCUMENTED LIMITATIONS.
- REJECTED.

A task cannot be approved while critical or high-severity problems remain.

---

# 21. GIT AND CHANGE MANAGEMENT

Protect the existing repository.

Before starting:

- Inspect git status.
- Inspect current branch.
- Inspect uncommitted changes.
- Inspect recent commits.
- Identify existing user modifications.

Never discard unknown changes.

Use a dedicated polish branch when appropriate.

Suggested branch:

feature/global-polish

Create logical commits.

Suggested format:

polish(ui): improve dragon inventory interface

polish(gameplay): improve progression feedback

polish(art): correct dragon wing anatomy

fix(security): validate leaderboard requests

test(regression): expand multiplayer coverage

Do not merge into main without successful validation.

Do not rewrite unrelated history.

---

# 22. EXECUTION PRIORITIES

Use this order unless the initial audit identifies a critical blocker.

PRIORITY 1:
Critical bugs, data integrity and security.

PRIORITY 2:
Existing dragon quality and wing corrections.

PRIORITY 3:
Global UI/UX polish.

PRIORITY 4:
Gameplay consistency and progression.

PRIORITY 5:
Performance and mobile.

PRIORITY 6:
World, animations and audio.

PRIORITY 7:
Social and multiplayer improvements.

PRIORITY 8:
Final documentation and release readiness.

The orchestrator may adjust the order when justified.

---

# 23. USER APPROVAL RULES

The user should not need to approve every small improvement.

Autonomously perform:

- Bug fixes.
- UI alignment.
- Minor visual improvements.
- Safe optimizations.
- Refactoring with verified behavior.
- Test additions.
- Documentation improvements.

Request approval before:

- Major gameplay redesigns.
- Significant economy changes.
- Removing existing features.
- Changing the identity of dragon species.
- Replacing approved dragon models.
- Breaking save schema changes.
- Introducing monetization.
- Publishing the game.
- Irreversible operations.

The game must remain unpublished.

---

# 24. FINAL ACCEPTANCE CRITERIA

Dragon Haven is considered polished only when:

1. All major systems have been audited.
2. Critical and high-priority bugs are resolved.
3. Existing gameplay remains functional.
4. UI is consistent.
5. UX is intuitive.
6. Dragon models follow the established quality standard.
7. Wing anatomy is corrected.
8. Animations are coherent.
9. Audio is appropriately integrated.
10. The world is visually consistent.
11. Economy is reviewed and balanced.
12. Mobile interfaces are optimized.
13. Controller support is reviewed.
14. Multiplayer architecture is reviewed.
15. Data persistence is secure.
16. Server authority is maintained.
17. Existing automated tests pass.
18. New relevant tests pass.
19. Documentation is up to date.
20. All tasks have independent QA approval.
21. Remaining limitations are documented.
22. No unapproved production deployment has occurred.

---

# 25. FINAL REPORT

Produce a professional report containing:

## PROJECT OVERVIEW

Current state of Dragon Haven.

## GLOBAL AUDIT

All discovered problems and improvements.

## TASK COMPLETION

Completed, pending and blocked tasks.

## THREE-AGENT REPORTS

Implementation, QA and optimization findings.

## DRAGON ART STATUS

All species, wing corrections, animations and remaining work.

## UI/UX STATUS

Interfaces inspected and improved.

## GAMEPLAY STATUS

Systems refined and balance changes.

## PERFORMANCE

Verified measurements and remaining risks.

## SECURITY

Verified protections and remaining risks.

## TEST RESULTS

Actual executed tests, passed tests, failed tests and untested areas.

## AUTOMATION STATUS

Explain whether automatic resumption was configured, what mechanism is actually supported, and how to continue after an interruption.

## RELEASE READINESS

What is still needed before publication.

---

# FINAL DIRECTIVE

You are not building another prototype.

You are polishing an existing playable game into a professional Roblox experience.

Every major task must use three specialized agents:

1. Specialist Implementer.
2. Independent QA Auditor.
3. Optimization and Experience Specialist.

The orchestrator must coordinate their work.

The project must remain resumable across interrupted Claude Code sessions.

Never lose progress.

Never bypass usage restrictions.

Never invent test results.

Never destroy existing working systems.

Never publish without explicit authorization.

Work methodically, autonomously and critically.

QUALITY OVER SPEED.

Start with the complete project audit.

Then create the prioritized polish roadmap.

Then begin the highest-priority task using the three-agent workflow.

Do not stop after producing a plan: implement, validate, correct and continue until the project reaches its release-readiness criteria.
