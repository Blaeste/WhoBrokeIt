-- The sorting rules on errors that were NOT used to write them (the 38 known ones are only checked outside the repo).
-- from = where the text comes from:
--   "real ..."     copied from a public GitHub issue (repo#number), cut after the lines that matter
--   "adapted ..."  same, but the error collector had removed "Interface/AddOns/" or a part was put together: restored by hand
--   "memory"       rebuilt from what the game is known to print
-- want = "sort addon sure|likely", written before the first run.

local CASES = {
	---- Blocked actions
	{ from = "adapted Questie#8651", kind = "forbidden", addon = "Questie", msg = "Questie tried to call UNKNOWN()", stack = [[
[C]: ?
[C]: in function 'UseItemByName'
[Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua]:436: in function 'handler'
[Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua]:752: in function <...terface/AddOns/Blizzard_FrameXML/SecureTemplates.lua:730>]],
		want = "blocked Questie sure" },
	{ from = "adapted Questie#8870 (another addon is in the stack, the game says Questie)", kind = "forbidden", addon = "Questie",
		msg = "Questie tried to call PurchaseBankTab()", stack = [[
[C]: in function 'PurchaseBankTab'
[Interface/AddOns/Blizzard_UIPanels_Game/Camelot/BankFrame.lua]:216: in function <.../AddOns/Blizzard_UIPanels_Game/Camelot/BankFrame.lua:215>
[C]: ?
[C]: in function 'SetParent'
[Interface/AddOns/BagBrother/core/features/uiOverrides.lua]:96: in function <...face/AddOns/BagBrother/core/features/uiOverrides.lua:90>
[C]: in function 'ShowUIPanel']], want = "blocked Questie sure" },
	{ from = "real ConsolePort#382 (wording of BugGrabber, no name given apart)", kind = "forbidden",
		msg = "[ADDON_ACTION_FORBIDDEN] AddOn 'ConsolePort' tried to call the protected function 'PurchaseBankTab()'.", want = "blocked ConsolePort sure" },
	{ from = "real WeakAuras2 issue (wording of the old error window)", kind = "blocked",
		msg = "ADDON_ACTION_BLOCKED: WeakAuras tried to call the protected function 'GetPlaystyleString()'.", want = "blocked WeakAuras sure" },
	{ from = "adapted AutoBar#143 (a macro)", kind = "forbidden", addon = "*** ForceTaint_Strong ***",
		msg = "*** ForceTaint_Strong *** tried to call SetRaidTarget()", stack = [[
[C]: in function 'SetRaidTarget'
[C]: in function 'RunScript'
[C]: in function 'RunMacroText'
[Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua]:461: in function 'handler']], want = "typed - sure" },
	{ from = "memory (what !ErrorLog writes for a macro)", kind = "blocked", addon = "?",
		msg = "*** ForceTaint_Strong *** a tenté d'appeler SendChatMessage()", want = "typed - sure" },
	{ from = "real ForeverAddons-Issues#41 (refused inside Blizzard's own code)", kind = "error",
		msg = "...ddOns/Blizzard_QuestNavigation/SuperTrackedFrame.lua:299: Action[SetPoint] failed because[SetPoint would result in anchor family connection]: attempted from: SuperTrackedFrame:SetPoint.", stack = [[
[C]: in function 'pcall'
[tail call]: ?
[C]: ?
[C]: in function 'SetPoint'
[Interface/AddOns/Blizzard_QuestNavigation/SuperTrackedFrame.lua]:299: in function 'InitializeNavigationFrame'
[Interface/AddOns/Blizzard_QuestNavigation/SuperTrackedFrame.lua]:19: in function <...ddOns/Blizzard_QuestNavigation/SuperTrackedFrame.lua:17>]],
		want = "blizzard Blizzard_QuestNavigation likely" },
	{ from = "real ForeverPlus#231", kind = "error",
		msg = "GameTooltip:GetRight(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: GameTooltip:GetRight().", stack = [[
[C]: in function 'GetRight'
[Interface/AddOns/ForeverPlus/Modules/Tooltip.lua]:699: in function <Interface/AddOns/ForeverPlus/Modules/Tooltip.lua:667>
[Interface/AddOns/ForeverPlus/Core/Core.lua]:345: in function <Interface/AddOns/ForeverPlus/Core/Core.lua:343>
[C]: in function 'SetTrainerService']], want = "blocked ForeverPlus likely" },

	---- Secret values
	{ from = "real ForeverAlts#3 (typing in the chat: only Blizzard in the stack)", kind = "error",
		msg = "...s/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua:713: attempt to perform arithmetic on a secret number value (execution tainted by 'ForeverAlts')", stack = [[
[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:713: in function 'UpdateHeader'
[C]: in function 'ClearFocus'
[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:273: in function 'ParseText']], want = "blocked ForeverAlts sure" },
	{ from = "real QuestieRouter#2 (from a key)", kind = "error",
		msg = "Interface/AddOns/QuestieRouter/Guide/Planner.lua:580: attempt to compare local 'name' (a secret string value, while execution tainted by 'QuestieRouter')", stack = [[
[tail call]: ?
[C]: ?
[Interface/AddOns/QuestieRouter/Guide/Planner.lua]:580: in function <Interface/AddOns/QuestieRouter/Guide/Planner.lua:573>
[C]: in function 'CameraOrSelectOrMoveStop'
[CAMERAORSELECTORMOVE]:4: in function <[string "CAMERAORSELECTORMOVE"]:1>]], want = "blocked QuestieRouter sure" },
	{ from = "adapted foreverauras#249 (code written by the player in an aura)", kind = "error",
		msg = "[string \"\"]:29: attempt to compare local 'creatureTypeIndex' (a secret number value, while execution tainted by 'ForeverAuras')", stack = [[
[tail call]: ?
[Interface/AddOns/ForeverAuras/ForeverAuras.lua]:177: in function <Interface/AddOns/ForeverAuras/ForeverAuras.lua:151>
[]:29: in function <[string ""]:4>
[C]: in function 'xpcall'
[Interface/AddOns/ForeverAuras/GenericTrigger.lua]:781: in function <Interface/AddOns/ForeverAuras/GenericTrigger.lua:701>]], want = "blocked ForeverAuras sure" },
	{ from = "memory (/run C_Timer.After: the code runs later, RunScript is no longer in the stack)", kind = "error",
		msg = "[string \"C_Timer.After(1,function() print(UnitName('target')..'!') end)\"]:1: attempt to compare a secret string value (execution tainted by '*** ForceTaint_Strong ***')",
		stack = "[C_Timer.After(1,function() print(UnitName('target')..'!') end)]:1: in function <[string \"C_Timer.After(1,function() print(UnitName('tar...\"]:1>",
		want = "typed - sure" },

	---- Code in a string
	{ from = "adapted foreverauras#172", kind = "error", msg = "[string \"local newActiveConditions = {};\"]:78: attempt to call a nil value", stack = [[
[local newActiveConditions = {};]:78: in function 'func'
[Interface/AddOns/ForeverAuras/Conditions.lua]:2061: in function 'RunConditions'
[Interface/AddOns/ForeverAuras/GenericTrigger.lua]:1289: in function 'ScanWithFakeEvent']], want = "broken ForeverAuras likely" },
	{ from = "adapted Warmup#4 (another addon called by an aura)", kind = "error", msg = "Interface/AddOns/!!Warmup/Warmup.lua:183: attempt to call upvalue 'lao' (a nil value)", stack = [[
[Interface/AddOns/!!Warmup/Warmup.lua]:183: in function 'LoadAddOn'
[return function() if InCombatLockdown() then return end]:22: in function 'OnInitialize'
[C]: in function 'xpcall'
[Interface/AddOns/WeakAuras/AuraEnvironment.lua]:374: in function 'ActivateAuraEnvironment']], want = "broken !!Warmup sure" },
	{ from = "real SuperDuperMacro#23 (a macro, old quotes)", kind = "error",
		msg = "[string \"local macroIndex = sdm_GetMacroIndex(471)...\"]:6: CreateMacro() failed, already have 120 macros", stack = [[
[C]: in function `CreateMacro'
[string "local macroIndex = sdm_GetMacroIndex(471)..."]:6: in main chunk
[C]: in function `RunScript']], want = "typed - sure" },
	{ from = "adapted Fontmancer#41 (RunScript called by an addon, not by the player)", kind = "error",
		msg = "Interface/AddOns/Fontmancer/Source/Callbacks.lua:22: attempt to call global 'canaccessvalue' (a nil value)", stack = [[
[Interface/AddOns/Fontmancer/Source/Callbacks.lua]:22: in function <Interface/AddOns/Fontmancer/Source/Callbacks.lua:11>
[C]: in function 'SetFont'
[Interface/AddOns/Enchantrix/EnxAutoDisenchant.lua]:707: in function <Interface/AddOns/Enchantrix/EnxAutoDisenchant.lua:661>
[*Stubby.xml:41_OnEvent]:1: in function <[string "*Stubby.xml:41_OnEvent"]:1>
[C]: ?
[C]: in function 'LoadAddOn'
[ if Stubby.GetConfig("Enchantrix", "LoadType") == "always" then end ]:2: in main chunk
[C]: in function 'RunScript'
[Interface/AddOns/Stubby/Stubby.lua]:914: in function <Interface/AddOns/Stubby/Stubby.lua:907>]], want = "broken Fontmancer sure" },
	{ from = "memory (/run calling an addon's function, which breaks: the addon's code is wrong. Was \"typed\" until the review)", kind = "error",
		msg = "Interface/AddOns/Bagnon/core/api.lua:12: attempt to index local 'frame' (a nil value)", stack = [[
[Interface/AddOns/Bagnon/core/api.lua]:12: in function 'Toggle'
[Bagnon:Toggle()]:1: in main chunk
[C]: in function 'RunScript'
[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:1235: in function '?']], want = "broken Bagnon sure" },
	{ from = "review (/run calls an addon, the message names no file)", kind = "error", msg = "bad argument #1 to 'SetText'", stack = [[
[C]: in function 'SetText'
[Interface/AddOns/Bagnon/core/api.lua]:12: in function 'Toggle'
[Bagnon:Toggle()]:1: in main chunk
[C]: in function 'RunScript'
[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:1235: in function '?']], want = "broken Bagnon likely" },
	{ from = "review (/run loads an addon with a syntax error: only the message names it)", kind = "error", msg = "Interface/AddOns/Bagnon/core/api.lua:12: unexpected symbol near '='", stack = [[
[C]: in function 'LoadAddOn'
[C]: in function 'RunScript'
[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:1235: in function '?']], want = "broken Bagnon sure" },
	{ from = "review (a path inside the typed code is not a call)", kind = "error", msg = "[string \"T:SetTexture('Interface/AddOns/Bagnon/a.tga')\"]:1: attempt to index global 'T' (a nil value)", stack = [[
[T:SetTexture('Interface/AddOns/Bagnon/a.tga')]:1: in main chunk
[C]: in function 'RunScript'
[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:1235: in function '?']], want = "typed - sure" },

	---- XML
	{ from = "real NeedToKnow#13", kind = "error", msg = "[string \"*NeedToKnow_Options.xml:178_OnLoad\"]:1: attempt to index field 'AppearancePanel' (a nil value)",
		stack = "[*NeedToKnow_Options.xml:178_OnLoad]:1: in function <[string \"*NeedToKnow_Options.xml:178_OnLoad\"]:1>",
		installed = { "Need", "NeedToKnow" }, want = "broken NeedToKnow likely" },
	{ from = "memory (OnLoad of a template: the name says nothing)", kind = "error", msg = "[string \"*:OnLoad\"]:1: attempt to call global 'Foo_OnLoad' (a nil value)",
		stack = "[*:OnLoad]:1: in function <[string \"*:OnLoad\"]:1>", want = "broken ? likely" },
	{ from = "real GuildBankSearch#3 (script inside an XML file)", kind = "error",
		msg = "[string \"Interface/AddOns/GuildBankSearch/TaintLess....\"]:56: attempt to index global 'InterfaceOptionsFrame' (a nil value)", stack = [[
[string "Interface/AddOns/GuildBankSearch/TaintLess.xml:<Scripts>"]:56: in main chunk
[string "=[C]"]: in function `LoadAddOn'
[string "@Interface/FrameXML/UIParent.lua"]:544: in function `UIParentLoadAddOn']], want = "broken GuildBankSearch sure" },
	{ from = "real ChatSounds#2", kind = "error", msg = "Interface/AddOns/ChatSounds/ChatSoundsOptionsFrame.xml:63 Unrecognized XML: TitleRegion", want = "broken ChatSounds sure" },

	---- Loading
	{ from = "real World-Quest-Tracker#25 (syntax, no stack)", kind = "error",
		msg = "Interface\\AddOns\\WorldQuestTracker\\locales\\enUS.lua:4: unexpected symbol near '@'", want = "broken WorldQuestTracker sure" },
	{ from = "real DungeonOptimizer#1 (a library file is a web page)", kind = "error",
		msg = "Interface/AddOns/DungeonOptimizer/Libs/LibStub/LibStub.lua:1: unexpected symbol near '404'", want = "broken DungeonOptimizer likely" },
	{ from = "real bdMinimap#9 (needs an addon that is missing)", kind = "error",
		msg = "Interface\\AddOns\\bdMinimap\\config.lua:62: attempt to index global 'bdConfigLib' (a nil value)",
		stack = "Interface\\AddOns\\bdMinimap\\config.lua:62: in main chunk", want = "broken bdMinimap sure" },
	{ from = "real Auctionator#1 (log of the game)", kind = "error", msg = "Couldn't open Interface\\AddOns\\Auctionator\\UI/Templates/Fonts.xml", want = "broken Auctionator sure" },
	{ from = "real bdCore#8", kind = "error", msg = "Interface\\AddOns\\bdCore\\scripts\\altpower.lua:24: Attempt to register unknown event \"UNIT_POWER\"",
		stack = "[C]: in function `RegisterEvent'\nInterface\\AddOns\\bdCore\\scripts\\altpower.lua:24: in main chunk", want = "broken bdCore sure" },

	---- Libraries
	{ from = "real Vendorer#29 (no path, Ace3 first)", kind = "error",
		msg = "AceEvent30Frame:RegisterEvent(): AceEvent30Frame:RegisterEvent(): Attempt to register unknown event \"CURSOR_UPDATE\"", stack = [[
[string "=[C]"]: in function `RegisterEvent'
[string "@Interface/AddOns/!Vendorer/libs/AceEvent-3.0/AceEvent-3.0.lua"]:33: in function `OnUsed'
[string "@Interface/AddOns/!Vendorer/libs/CallbackHandler-1.0/CallbackHandler-1.0.lua"]:168: in function `RegisterEvent'
[string "@Interface/AddOns/!Vendorer/core.lua"]:342: in function <Interface/AddOns/!Vendorer/core.lua:334>]], want = "broken !Vendorer likely" },
	{ from = "real prat-3-0#226 (libraries of two other addons)", kind = "error",
		msg = "...ace\\AddOns\\Attune\\Libs\\AceEvent-3.0\\AceEvent-3.0.lua:33: Attempt to register unknown event \"PARTY_MEMBERS_CHANGED\"", stack = [[
[string "=(tail call)"]: ?
[string "=[C]"]: in function `RegisterEvent'
[string "@Interface\AddOns\Attune\Libs\AceEvent-3.0\AceEvent-3.0.lua"]:33: in function `OnUsed'
[string "@Interface\AddOns\Atlas\Libs\CallbackHandler-1.0\CallbackHandler-1.0.lua"]:142: in function `RegisterEvent'
[string "@Interface\AddOns\Prat-3.0\modules\PlayerNames.lua"]:1132: in function `OnModuleEnable']], want = "broken Prat-3.0 likely" },
	{ from = "real arkinventory#1715 (folders 'Externals' and 'External'), next line from memory", kind = "error",
		msg = "...rkInventory\\Externals\\Ace3\\AceEvent\\AceEvent-3.0.lua:33: Attempt to register unknown event \"WEAR_EQUIPMENT_SET\"", stack = [[
[string "=[tsm error check]"]:1: in main chunk
[string "=(tail call)"]: ?
[string "=[C]"]: in function `RegisterEvent'
[string "@Interface\AddOns\ArkInventory\Externals\Ace3\AceEvent\AceEvent-3.0.lua"]:33: in function `OnUsed'
[string "@Interface\AddOns\TradeSkillMaster\External\EmbeddedLibs\CallbackHandler-1.0\CallbackHandler-1.0.lua"]:142: in function `RegisterEvent'
[string "@Interface\AddOns\Outfitter\Outfitter.lua"]:88: in function `Enable']], want = "broken Outfitter likely" },
	{ from = "real BirdFacts#3 (called through a library of AtlasLoot)", kind = "error",
		msg = "Interface/AddOns/BirdFacts/BirdFacts.lua:93: bad argument #1 to 'lower' (string expected, got nil)", stack = [[
[C]: in function 'lower'
[Interface/AddOns/BirdFacts/BirdFacts.lua]:93: in function '?'
[Interface/AddOns/AtlasLootClassic/Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua]:109: in function <...sic/Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua:109>]],
		want = "broken BirdFacts sure" },
	{ from = "real Bagnon#1246 (its own library breaks)", kind = "error",
		msg = "...nterface\\AddOns\\KeystoneManager\\Libs\\StdUi\\StdUi.lua:127: attempt to call method 'SetBackdrop' (a nil value)", stack = [[
[string "@Interface\AddOns\KeystoneManager\Libs\StdUi\StdUi.lua"]:127: in function `ApplyBackdrop'
[string "@Interface\AddOns\KeystoneManager\Libs\StdUi\widgets\Basic.lua"]:20: in function `Panel'
[string "@Interface\AddOns\KeystoneManager\Options.lua"]:118: in function `RegisterOptionWindow']], want = "broken KeystoneManager likely" },
	{ from = "real World-Quest-Tracker#2 (missing library, only library folders)", kind = "error",
		msg = "Interface\\AddOns\\WorldQuestTracker\\libs\\DF\\fw.lua:2913: Cannot find a library instance of \"LibDeflate\".", stack = [[
[C]: in function `error'
...e\AddOns\Accountant_Classic\Libs\LibStub\LibStub.lua:38: in function `GetLibrary'
Interface\AddOns\WorldQuestTracker\libs\DF\fw.lua:2913: in main chunk]], want = "library WorldQuestTracker likely" },
	{ from = "real RideTheWind#4 (library of RareScanner, folder 'ExternalLibs')", kind = "error",
		msg = "Interface/AddOns/RideTheWind/GUI/Views/RaceView.lua:7: Usage: EmbedLibrary(addon, libname, silent, offset): 'libname' - Cannot find a library instance of \"AceTimer-3.0\".", stack = [[
[string "@Interface/AddOns/RareScanner/ExternalLibs/AceAddon-3.0/AceAddon-3.0.lua"]:185: in function `EmbedLibrary'
[string "@Interface/AddOns/RideTheWind/GUI/Views/RaceView.lua"]:7: in main chunk]], want = "library RideTheWind sure" },
	{ from = "memory (library in a folder with its own name, no path in the message)", kind = "error", msg = "bad argument #2 to 'format' (number expected, got nil)", stack = [[
[C]: in function 'format'
[Interface/AddOns/TitanPanel/Embeds/LibDataBroker-1.1/LibDataBroker-1.1.lua]:40: in function 'NewDataObject'
[Interface/AddOns/Broker_Clock/Clock.lua]:9: in main chunk]], want = "broken Broker_Clock likely" },
	{ from = "adapted PetJournal-Enhanced#3 (a library installed as an addon)", kind = "error",
		msg = "Interface/AddOns/Blizzard_SharedXML/HybridScrollFrame.lua:135: attempt to index local 'self' (a nil value)", stack = [[
[C]: ?
[Interface/AddOns/Blizzard_SharedXML/HybridScrollFrame.lua]:135: in function 'HybridScrollFrame_GetOffset'
[Interface/AddOns/Ace3/CallbackHandler-1.0/CallbackHandler-1.0.lua]:119: in function <...Ons/Ace3/CallbackHandler-1.0/CallbackHandler-1.0.lua:119>
[Interface/AddOns/PetJournalEnhanced/modules/Sorting.lua]:394: in function 'SortPets']], want = "broken PetJournalEnhanced likely" },

	---- Too much
	{ from = "adapted wow-addon-xpgoldtracker#3 (the nearest code, not always the one to blame)", kind = "error",
		msg = ".../Blizzard_ObjectAPI/Mainline/AsyncCallbackSystem.lua:74: C stack overflow", stack = [[
[C]: ?
[C]: in function 'accessor'
[Interface/AddOns/Auctionator/Source/API/v1/GetAuctionPrice.lua]:35: in function <...AddOns/Auctionator/Source/API/v1/GetAuctionPrice.lua:18>
[C]: in function 'pcall'
[Interface/AddOns/XPGoldTracker/Core/Compatibility.lua]:7: in function <...nterface/AddOns/XPGoldTracker/Core/Compatibility.lua:5>]], want = "broken Auctionator likely" },
	{ from = "real modui_classic#76 (nothing to read)", kind = "error", msg = "C stack overflow", stack = "[C]: ?\n[C]: ?\n[C]: ?", want = "broken ? likely" },
	{ from = "real EasySetCollection#20", kind = "error", msg = "...terface/AddOns/EasySetCollection/Modules/Sources.lua:530: script ran too long", stack = [[
[Interface/AddOns/EasySetCollection/Modules/Sources.lua]:530: in function <...terface/AddOns/EasySetCollection/Modules/Sources.lua:513>
[Interface/AddOns/EasySetCollection/Modules/Sources.lua]:809: in function 'ClassifyGroup']], want = "broken EasySetCollection sure" },

	---- Second round: 22 newer real errors, looked at only after the rules were changed. These three failed with the first
	---- rules, the first of them with the changed ones too.
	{ from = "real polestar#7233 (tainted, but not a word about secrets)", kind = "error",
		msg = "Interface/AddOns/Blizzard_FrameXMLUtil/AuraUtil.lua:466: attempted to index a table that cannot be accessed while tainted (execution tainted by 'Polestar')", stack = [[
[Interface/AddOns/Blizzard_FrameXMLUtil/AuraUtil.lua]:466: in function 'IsBigDefensive'
[Interface/AddOns/Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua]:465: in function 'ProcessAura']], want = "blocked Polestar sure" },
	{ from = "real WrathClassicAPI#7 (every path is cut)", kind = "error",
		msg = "...ace\\AddOns\\!!!WrathClassicAPI\\FrameXML\\SlashCommands.lua:9: attempt to call field 'AddSecureSlashCommand' (a nil value)",
		stack = "...ace\\AddOns\\!!!WrathClassicAPI\\FrameXML\\SlashCommands.lua:9: in main chunk", want = "broken !!!WrathClassicAPI sure" },
	{ from = "real CooldownManagerUtils#6 (the game's error window is first in the stack)", kind = "error",
		msg = "...ddOns/CooldownManagerUtils/libs/D4Lib/D4Profiler.lua:2210: attempt to call a nil value", stack = [[
[Interface/AddOns/Blizzard_ScriptErrors/Blizzard_ScriptErrors.lua]:59: in function <...dOns/Blizzard_ScriptErrors/Blizzard_ScriptErrors.lua:50>
[Interface/AddOns/CooldownManagerUtils/libs/D4Lib/D4Errors.lua]:2361: in function <.../AddOns/CooldownManagerUtils/libs/D4Lib/D4Errors.lua:2350>]],
		want = "broken CooldownManagerUtils likely" },

	---- Blizzard's code called by an addon, other error catchers
	{ from = "memory (hooksecurefunc: the hook passes a wrong value to Blizzard's code)", kind = "error",
		msg = "...face/AddOns/Blizzard_SharedXMLBase/TableUtil.lua:220: bad argument #1 to 'pairs' (table expected, got nil)", stack = [[
[C]: in function 'pairs'
[Interface/AddOns/Blizzard_SharedXMLBase/TableUtil.lua]:220: in function 'CopyTable'
[Interface/AddOns/FrameMover/Hooks.lua]:61: in function <Interface/AddOns/FrameMover/Hooks.lua:55>
[C]: in function 'UpdateContainerFrameAnchors'
[Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua]:900: in function 'OnShow']], want = "broken FrameMover likely" },
	{ from = "real Tukui#1 (Blizzard's code outside AddOns)", kind = "error", msg = "Interface\\FrameXML\\RestrictedInfrastructure.lua:189: attempt to index local 'frame' (a nil value)", stack = [[
Interface\FrameXML\RestrictedInfrastructure.lua:189: in function <Interface\FrameXML\RestrictedInfrastructure.lua:187>
Interface\FrameXML\SecureGroupHeaders.lua:727: in function <Interface\FrameXML\SecureGroupHeaders.lua:700>]], want = "blizzard ? likely" },
	{ from = "real Carbonite.Gathermate2_Data#2 (TSM's error catcher is first in the stack)", kind = "error", msg = "Interface\\AddOns\\Carbonite\\Carbonite.lua:3827: script ran too long", stack = [[
[string "@Interface\AddOns\TradeSkillMaster\LibTSM\Service\ErrorHandler.lua"]:758: in function <...Ons\TradeSkillMaster\LibTSM\Service\ErrorHandler.lua:717>
[string "=(tail call)"]: ?
[string "=[C]"]: in function `unpack'
[string "@Interface\AddOns\Carbonite\Carbonite.lua"]:3827: in function `Split']], want = "broken Carbonite sure" },
	{ from = "adapted WoWUIBugs#698 (BugGrabber is first in the stack, no path in the message)", kind = "error", msg = "bad argument #1 to 'unpack' (table expected, got nil)", stack = [[
[Interface/AddOns/!BugGrabber/BugGrabber.lua]:485: in function <Interface/AddOns/!BugGrabber/BugGrabber.lua:485>
[C]: in function 'unpack'
[Interface/AddOns/Gatherer/GatherDB.lua]:77: in function 'Add']], want = "broken Gatherer likely" },
	{ from = "ours: an addon's code called by a macro", kind = "error",
		msg = "Interface/AddOns/Bagnon/Core.lua:5: attempt to compare a secret number value (execution tainted by '*** ForceTaint_Strong ***')",
		stack = "[Interface/AddOns/Bagnon/Core.lua]:5: in function 'Open'", want = "broken Bagnon likely" },
	{ from = "memory (ours: named like the others)", kind = "error", msg = "Interface/AddOns/!WhoBrokeIt/Verdict.lua:10: attempt to index a nil value",
		stack = "[Interface/AddOns/!WhoBrokeIt/Verdict.lua]:10: in function 'Verdict'", want = "broken !WhoBrokeIt sure" },
}

for _, case in ipairs(CASES) do
	Test("sort: " .. case.from, function()
		local names = {}
		for _, name in ipairs(case.installed or {}) do names[#names + 1] = { name = name } end
		local ns = { ADDON = "!WhoBrokeIt", Addons = { List = function() return names end } }
		assert(loadfile(ROOT .. "/!WhoBrokeIt/Sort.lua"))("!WhoBrokeIt", ns)
		local sort, addon, sure = ns.Sort({ kind = case.kind, msg = case.msg, stack = case.stack, addon = case.addon })
		eq(sort .. " " .. addon .. " " .. (sure and "sure" or "likely"), case.want, "answer")
	end)
end
