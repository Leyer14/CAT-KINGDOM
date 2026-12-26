extends RefCounted
## Original CAT KINGDOM item definitions. Values and recipes live here, not in UI.
const RARITIES := ["Обычный", "Необычный", "Редкий", "Эпический", "Легендарный"]
const COLORS := ["#9aa9ae", "#80c98b", "#70b9eb", "#c393ef", "#f4c365"]
const CATEGORIES := {"all": "Все", "weapon": "Оружие", "armor": "Броня", "consumable": "Припасы", "material": "Ресурсы", "relic": "Реликвии"}
const SLOTS := {"weapon": "Оружие", "head": "Голова", "body": "Доспех", "boots": "Лапы", "charm": "Талисман"}
const ITEMS := {
 "seed_carrot": {"name": "Семена моркови", "category": "material", "rarity": 0, "stack": 99, "price": 4, "icon": 4, "farm_icon": [5, 0], "description": "Посади на деревенской грядке клавишей E, затем полей. H — выбрать семена."},
 "seed_wheat": {"name": "Зёрна пшеницы", "category": "material", "rarity": 0, "stack": 99, "price": 5, "icon": 4, "farm_icon": [5, 1], "description": "Семена для полей у мельницы. Из пшеницы готовят дорожный паёк."},
 "seed_cabbage": {"name": "Семена капусты", "category": "material", "rarity": 0, "stack": 99, "price": 6, "icon": 4, "farm_icon": [5, 2], "description": "Одна грядка даёт три кочана. Семена продаются в хозяйстве без ограничения."},
 "seed_tomato": {"name": "Семена томатов", "category": "material", "rarity": 0, "stack": 99, "price": 7, "icon": 4, "farm_icon": [5, 3], "description": "Любят воду и тёплое солнце. Купить можно у полей: H."},
 "seed_pumpkin": {"name": "Семена тыквы", "category": "material", "rarity": 0, "stack": 99, "price": 9, "icon": 4, "farm_icon": [5, 4], "description": "Крупный осенний урожай. Самый долгий рост и сытная мякоть."},
 "carrot": {"name": "Свежая морковь", "category": "consumable", "rarity": 0, "stack": 20, "price": 8, "icon": 6, "farm_icon": [4, 0], "heal": 18, "description": "Сладкий хруст. Восстанавливает 18 здоровья. Можно продать или получить семена."},
 "wheat": {"name": "Сноп пшеницы", "category": "material", "rarity": 0, "stack": 99, "price": 7, "icon": 4, "farm_icon": [4, 1], "description": "Золотое зерно для дорожного пайка. Часть урожая оставь на посев."},
 "cabbage": {"name": "Кочан капусты", "category": "consumable", "rarity": 0, "stack": 20, "price": 12, "icon": 6, "farm_icon": [4, 2], "heal": 30, "description": "Хрустящие листья с огорода. Восстанавливает 30 здоровья."},
 "tomato": {"name": "Спелый томат", "category": "consumable", "rarity": 0, "stack": 20, "price": 10, "icon": 6, "farm_icon": [4, 3], "heal": 20, "description": "Сочный деревенский урожай. Восстанавливает 20 здоровья."},
 "pumpkin": {"name": "Медовая тыква", "category": "consumable", "rarity": 1, "stack": 20, "price": 24, "icon": 6, "farm_icon": [4, 4], "heal": 45, "description": "Тёплая мякоть пахнет осенью. Восстанавливает 45 здоровья."},
 "farm_ration": {"name": "Деревенский паёк", "category": "consumable", "rarity": 1, "stack": 20, "price": 26, "icon": 8, "heal": 40, "stamina": 25, "description": "Лепёшка с морковью из собственного урожая. Восстанавливает 40 здоровья и 25 выносливости."},
 "wood": {"name": "Сосновое полено", "category": "material", "rarity": 0, "stack": 99, "price": 3, "icon": 0, "description": "Пахнет хвоей. Основа рукоятей и кузнечного угля."},
 "stone": {"name": "Крепкий камень", "category": "material", "rarity": 0, "stack": 99, "price": 3, "icon": 1, "description": "Гладкий речной камень для заточки и укрепления брони."},
 "ore": {"name": "Железная руда", "category": "material", "rarity": 1, "stack": 99, "price": 10, "icon": 2, "description": "Тяжёлые вкрапления металла поблёскивают в породе."},
 "crystal": {"name": "Лунный кристалл", "category": "material", "rarity": 2, "stack": 99, "price": 24, "icon": 3, "description": "Хранит холодный свет рощи. Нужен для редкой экипировки."},
 "herb": {"name": "Лечебный лист", "category": "material", "rarity": 1, "stack": 99, "price": 5, "icon": 4, "description": "Болотная трава. Отвар возвращает силы путникам."},
 "leather": {"name": "Мягкая кожа", "category": "material", "rarity": 0, "stack": 99, "price": 7, "icon": 5, "description": "Прочная выделанная кожа для лёгких доспехов."},
 "berry": {"name": "Лесные ягоды", "category": "consumable", "rarity": 0, "stack": 20, "price": 8, "icon": 6, "heal": 25, "description": "Сладкая горсть. Восстанавливает 25 здоровья."},
 "potion": {"name": "Алый настой", "category": "consumable", "rarity": 1, "stack": 20, "price": 28, "icon": 7, "heal": 60, "description": "Зелье травника. Восстанавливает 60 здоровья."},
 "tonic": {"name": "Мятный тоник", "category": "consumable", "rarity": 1, "stack": 20, "price": 22, "icon": 8, "stamina": 50, "description": "Прохладный глоток. Восстанавливает 50 выносливости."},
 "sword": {"name": "Меч странника", "category": "weapon", "slot": "weapon", "rarity": 0, "stack": 1, "price": 35, "icon": 9, "attack": 8, "description": "Надёжный клинок с медным навершием. Каждый уровень даёт +3 к атаке."},
 "iron_sword": {"name": "Железный коготь", "category": "weapon", "slot": "weapon", "rarity": 1, "stack": 1, "price": 95, "icon": 10, "attack": 14, "description": "Клинок деревенской кузни. Тяжёлый, но превосходно сбалансирован."},
 "moonblade": {"name": "Лунный шип", "category": "weapon", "slot": "weapon", "rarity": 2, "stack": 1, "price": 240, "icon": 11, "attack": 22, "description": "Кристаллическое лезвие звенит в лунном свете."},
 "emberblade": {"name": "Угольная заря", "category": "weapon", "slot": "weapon", "rarity": 3, "stack": 1, "price": 460, "icon": 12, "attack": 32, "description": "Редкий трофей древней кузни. Под золой тлеет пламя."},
 "crownblade": {"name": "Клинок королевства", "category": "weapon", "slot": "weapon", "rarity": 4, "stack": 1, "price": 900, "icon": 13, "attack": 45, "description": "Золотой знак хранителя. Добывается лишь из сокровищ Стража."},
 "hood": {"name": "Капюшон следопыта", "category": "armor", "slot": "head", "rarity": 1, "stack": 1, "price": 55, "icon": 14, "defense": 3, "description": "Вырезы под уши и плотная подкладка. Каждый уровень даёт +2 к защите."},
 "vest": {"name": "Кожаный жилет", "category": "armor", "slot": "body", "rarity": 0, "stack": 1, "price": 65, "icon": 15, "defense": 5, "description": "Лёгкий жилет: не мешает прыжку и смягчает удары."},
 "moonmail": {"name": "Лунный доспех", "category": "armor", "slot": "body", "rarity": 2, "stack": 1, "price": 280, "icon": 16, "defense": 12, "description": "Кольца из лунного сплава. Работа настоящего мастера."},
 "boots": {"name": "Сапоги тихого шага", "category": "armor", "slot": "boots", "rarity": 1, "stack": 1, "price": 60, "icon": 17, "defense": 3, "description": "Мягкие подошвы для кошачьих лап."},
 "charm": {"name": "Янтарная лапа", "category": "relic", "slot": "charm", "rarity": 3, "stack": 1, "price": 320, "icon": 18, "attack": 3, "defense": 3, "description": "Крошечная лапа застыла в янтаре. Талисман храброго путника."},
 "heart": {"name": "Сердце рощи", "category": "relic", "slot": "charm", "rarity": 4, "stack": 1, "price": 650, "icon": 19, "attack": 6, "defense": 6, "description": "Живая искра древнего леса. Стражи берегут её веками."}
}
const RECIPES := {
 "potion": {"item": "potion", "count": 1, "cost": {"herb": 3, "berry": 2}, "gold": 4},
 "tonic": {"item": "tonic", "count": 1, "cost": {"herb": 2, "crystal": 1}, "gold": 3},
 "iron_sword": {"item": "iron_sword", "count": 1, "cost": {"ore": 5, "wood": 4}, "gold": 20},
 "moonblade": {"item": "moonblade", "count": 1, "cost": {"ore": 8, "crystal": 4, "wood": 3}, "gold": 60},
 "hood": {"item": "hood", "count": 1, "cost": {"leather": 3, "herb": 2}, "gold": 10},
 "vest": {"item": "vest", "count": 1, "cost": {"leather": 5, "ore": 2}, "gold": 15},
 "moonmail": {"item": "moonmail", "count": 1, "cost": {"ore": 10, "crystal": 5, "leather": 3}, "gold": 70},
 "boots": {"item": "boots", "count": 1, "cost": {"leather": 4, "wood": 2}, "gold": 12},
 "seed_carrot": {"item": "seed_carrot", "count": 2, "cost": {"carrot": 1}, "gold": 0},
 "seed_wheat": {"item": "seed_wheat", "count": 2, "cost": {"wheat": 1}, "gold": 0},
 "seed_cabbage": {"item": "seed_cabbage", "count": 2, "cost": {"cabbage": 1}, "gold": 0},
 "seed_tomato": {"item": "seed_tomato", "count": 2, "cost": {"tomato": 1}, "gold": 0},
 "seed_pumpkin": {"item": "seed_pumpkin", "count": 2, "cost": {"pumpkin": 1}, "gold": 0},
 "farm_ration": {"item": "farm_ration", "count": 1, "cost": {"wheat": 2, "carrot": 1}, "gold": 0}
}
const SHOP := {"berry": 18, "potion": 6, "tonic": 6, "ore": 30, "leather": 24, "iron_sword": 2, "hood": 2, "boots": 2}
const LOOT := {
 "slime": {"coins": [3, 7], "guaranteed": {"herb": 1}, "rolls": [["berry", 45], ["stone", 40], ["potion", 15]]},
 "wolf": {"coins": [6, 12], "guaranteed": {"leather": 2}, "rolls": [["berry", 50], ["herb", 40], ["hood", 10]]},
 "boar": {"coins": [8, 16], "guaranteed": {"leather": 3}, "rolls": [["ore", 60], ["herb", 30], ["boots", 10]]},
 "wraith": {"coins": [12, 22], "guaranteed": {"crystal": 1}, "rolls": [["tonic", 60], ["potion", 30], ["moonblade", 10]]},
 "boss": {"coins": [75, 100], "guaranteed": {"crystal": 4}, "rolls": [["emberblade", 45], ["charm", 40], ["crownblade", 15]]},
 "chest": {"coins": [18, 35], "guaranteed": {"ore": 3, "potion": 1}, "rolls": [["leather", 45], ["hood", 35], ["moonblade", 20]]},
 "ancient": {"coins": [50, 80], "guaranteed": {"crystal": 3}, "rolls": [["moonmail", 45], ["charm", 40], ["heart", 15]]}
}
