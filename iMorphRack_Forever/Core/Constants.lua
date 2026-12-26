-- iMorph Rack (Forever) : races, emplacements, catégories, commandes d'apparence
local _, ns = ...

ns.ICON = "Interface\\AddOns\\iMorphRack_Forever\\media\\icon"

ns.RACES = {
    { id = 1, name = "Human", atlas = "human", bg = "human" },
    { id = 2, name = "Orc", atlas = "orc", bg = "orc" },
    { id = 3, name = "Dwarf", atlas = "dwarf", bg = "dwarf" },
    { id = 4, name = "Night Elf", atlas = "nightelf", bg = "nightelf" },
    { id = 5, name = "Undead", atlas = "undead", bg = "scourge" },
    { id = 6, name = "Tauren", atlas = "tauren", bg = "tauren" },
    { id = 7, name = "Gnome", atlas = "gnome", bg = "gnome" },
    { id = 8, name = "Troll", atlas = "troll", bg = "troll" },
}

-- Races ajoutées après Vanilla : iMorph les accepte seulement si le client a les modèles
ns.EXTRA_RACES = {
    { id = 95, name = "High Order Skyborne", atlas = "skyborne" },
    { id = 96, name = "Windshaper Skyborne", atlas = "skyborne" },
    { id = 9,  name = "Goblin", atlas = "goblin", bg = "goblin" },
    { id = 10, name = "Blood Elf", atlas = "bloodelf", bg = "bloodelf" },
    { id = 11, name = "Draenei", atlas = "draenei", bg = "draenei" },
    { id = 22, name = "Worgen", atlas = "worgen", bg = "worgen" },
    { id = 24, name = "Pandaren", atlas = "pandaren", bg = "pandaren" },
    { id = 27, name = "Nightborne", atlas = "nightborne", bg = "nightborne" },
    { id = 28, name = "Highmountain Tauren", atlas = "highmountain", bg = "highmountaintauren" },
    { id = 29, name = "Void Elf", atlas = "voidelf", bg = "voidelf" },
    { id = 30, name = "Lightforged Draenei", atlas = "lightforged", bg = "lightforgeddraenei" },
    { id = 31, name = "Zandalari Troll", atlas = "zandalari", bg = "zandalaritroll" },
    { id = 32, name = "Kul Tiran", atlas = "kultiran", bg = "kultiran" },
    { id = 34, name = "Dark Iron Dwarf", atlas = "darkirondwarf", bg = "darkirondwarf" },
    { id = 35, name = "Vulpera", atlas = "vulpera", bg = "vulpera" },
    { id = 36, name = "Mag'har Orc", atlas = "magharorc", bg = "magharorc" },
    { id = 37, name = "Mechagnome", atlas = "mechagnome", bg = "mechagnome" },
    { id = 52, name = "Dracthyr", atlas = "dracthyr", bg = "dracthyr" },
    { id = 84, name = "Earthen", atlas = "earthen", bg = "earthen" },
    { id = 12, name = "Fel Orc", icon = "Achievement_Boss_KargathBladefist_01" },
    { id = 13, name = "Naga", icon = "Achievement_Boss_LadyVashj" },
    { id = 14, name = "Broken", icon = "Achievement_Boss_Exarch_Maladaar" },
    { id = 15, name = "Skeleton", icon = "Achievement_Boss_Amnennar_the_Coldbringer" },
    { id = 16, name = "Vrykul", icon = "INV_Misc_Head_Vrykul" },
    { id = 17, name = "Tuskarr", icon = "INV_Misc_Head_Tuskarr" },
    { id = 18, name = "Forest Troll", icon = "Achievement_Boss_Zuljin" },
    { id = 19, name = "Taunka", icon = "Achievement_Character_Tauren_Male" },
    { id = 20, name = "Northrend Skeleton", icon = "Achievement_Boss_KelThuzad_01" },
    { id = 21, name = "Ice Troll", icon = "Achievement_Boss_Galdarah" },
}

ns.SLOTS = {
    { id = 1,  name = "Head", atlas = "transmog-gearslot-unassigned-head" },
    { id = 3,  name = "Shoulders", atlas = "transmog-gearslot-unassigned-shoulders" },
    { id = 4,  name = "Shirt", atlas = "transmog-gearslot-unassigned-shirt" },
    { id = 5,  name = "Chest", atlas = "transmog-gearslot-unassigned-chest" },
    { id = 6,  name = "Waist", atlas = "transmog-gearslot-unassigned-waist" },
    { id = 7,  name = "Legs", atlas = "transmog-gearslot-unassigned-legs" },
    { id = 8,  name = "Feet", atlas = "transmog-gearslot-unassigned-feet" },
    { id = 9,  name = "Wrists", atlas = "transmog-gearslot-unassigned-wrist" },
    { id = 10, name = "Hands", atlas = "transmog-gearslot-unassigned-hands" },
    { id = 15, name = "Back", atlas = "transmog-gearslot-unassigned-back" },
    { id = 16, name = "Main hand", atlas = "transmog-gearslot-unassigned-mainhand" },
    { id = 17, name = "Off hand", atlas = "transmog-gearslot-unassigned-offhand" },
    { id = 18, name = "Ranged", atlas = "transmog-gearslot-unassigned-ranged" },
    { id = 19, name = "Tabard", atlas = "transmog-gearslot-unassigned-tabard" },
}

-- Catégories d'objet (classe * 100 + sous-classe)
ns.CATEGORIES = {
    { id = 401, name = "Cloth" }, { id = 402, name = "Leather" }, { id = 403, name = "Mail" },
    { id = 404, name = "Plate" }, { id = 400, name = "Misc. armor" }, { id = 405, name = "Cosmetic" }, { id = 406, name = "Shield" },
    { id = 200, name = "One-handed axe" }, { id = 201, name = "Two-handed axe" },
    { id = 204, name = "One-handed mace" }, { id = 205, name = "Two-handed mace" },
    { id = 207, name = "One-handed sword" }, { id = 208, name = "Two-handed sword" },
    { id = 215, name = "Dagger" }, { id = 213, name = "Fist weapon" }, { id = 206, name = "Polearm" },
    { id = 217, name = "Spear" }, { id = 210, name = "Staff" }, { id = 202, name = "Bow" },
    { id = 218, name = "Crossbow" }, { id = 203, name = "Gun" }, { id = 216, name = "Thrown" },
    { id = 219, name = "Wand" }, { id = 220, name = "Fishing pole" }, { id = 214, name = "Misc. weapon" },
}
