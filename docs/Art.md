# 美术素材与生成记录

两幅概念图来自项目最初的美术设计。内置 imagegen 参考原图生成了空摊、两张首页插画、应用图标和透明关键姿势。所有运行时资产在 `Sources/BakeryScene/Resources/Art`。首版运行无需联网，也不需要图像生成服务。

`Frames.json` 按原图左上角像素记下每个姿势的区域和关键位置。前四个数字是左、上、右、下边界（右下不含）。后两个是腰线或脚底锚点，最后两个可选数字标出夹尖、袋口等接触位置。Goods 的最后一格取筐的前沿，同一张纹理重复使用可挡住筐内的面包。坐标不一定等分，切勿直接按等宽网格裁切。

下面保留实际生成提示词，便于复核和重新制作。同一提示词的结果可能不同，新图需要重新标定。

## DeveloperFox.png

内置 ImageGen 以 `Notices.png` 左半边的番茄为参考，绘制了戴圆眼镜、抱着配方本的狐狸。透明成品放在 `Sources/BakeryScene/Resources/Art/DeveloperFox.png`，大小为 1254 × 1254。试营业指引、工具选项和清除结果共用这张图。进入开发者模式或清除数据前的询问使用原先带问号的番茄。

```text
Use case: identity-preserve
Asset type: ONE isolated, transparent mascot portrait for the top of a small, warm stitched wooden sign in a cozy bakery app.
Reference: Use ONLY the orange fox on the left half of the supplied portrait sheet as the character reference. Preserve exactly the same baby plush fox's face proportions, bright russet fuzzy fur, white muzzle, glistening dark round bead eyes, tiny triangular nose, fluffy ears, mustard polka-dot neckerchief, cream knit sweater and blue denim apron. Similar cheerful handcrafted stop-motion style. Ignore the bunny and remove the floating question mark.
Create a delightful new pose for that same single fox as a little bakery developer. One sweet chubby fox looking straight at us with a gentle, clever open smile, wearing tiny round warm bronze wire-rim glasses low on the bridge of the nose, both eyes clearly visible, no glare. On the viewer's left it holds up one small plump paw, with little toasted brown paw pads showing, as if waving to guide us towards the top-left corner. On the viewer's right its other paw hugs a little tan recipe notebook with one simple embroidered wheat sprig, a short pencil tucked behind, no writing. Keep a hint of fluffy orange and white fox tail curving behind the torso. Warm honey morning window light from the upper left, balanced cream fill. Tactile plush detail at edges. Front view from waist up. Head large and cute, centered, ears tall and fully inside square with a narrow clear margin, both paws fully visible. Fill nearly the entire square. The bottom of the apron may run off the lower edge because the character peeks from behind the UI panel. Keep both paws and the notebook well above the lower 15 percent. No furniture, no sign, no labels, no letters, no logos, no bubbles, no symbols floating around, no other character. No floor, no scenery, no white border, no shadow outside the character. A single subject on a genuine transparent alpha background. Square 1024 by 1024 PNG.
```

## MusicCovers.png

内置 ImageGen 生成了一张完整的封面图集，应用资源位于 `Sources/BakeryScene/Resources/Art/MusicCovers.png`。按从左到右、从上到下的顺序，六格分别对应《糖霜初雪》《窗边暖灯》《窗台晨光》《麦田小径》《街角拿铁》《云朵慢行》。每格 512 × 512，曲名和风格由 SwiftUI 绘制，界面只取每格内部区域，避免边缘串色。

```text
Use case: illustration-story
Asset type: ONE unified regular texture atlas called MusicCovers, for a SwiftUI bakery music shelf. A single opaque 1536 × 1024 landscape 3:2 picture, exactly 3 equal columns by 2 equal rows. Six adjacent square scenes, each 512 × 512. This must be usable as a texture sheet: panels butt against one another precisely at x=512, x=1024 and y=512, full bleed, no gaps, no rounded corners, no printed dividers, no margins, no framing. NO text, NO letters, NO numbers, NO UI anywhere.
Primary request: create one polished matching collection of miniature handcrafted storybook scenes for the soft warm world of a little European animal bakery. Think high-end stop motion diorama photography, tiny rounded shapes, wood and felt textures, warm soft rim light, depth of field and atmospheric light, soft bokeh, exquisite tangible detail. Very simple and readable even as a tiny thumbnail. Rich pleasing but gentle colors. Each square has ONE clearly recognizable, big centered hero silhouette in its central 68%, allowing a light crop all around. No subjects cross boundaries. No human figures. No fox or rabbit needed. Every image has a distinctive overall color, matching the same crafted miniature aesthetic.
TOP LEFT - frosty mint blue and cranberry red. A large round crystal snow globe on a red wooden music box base, inside a little sugar-dusted Christmas pine tree with golden star, tiny snowflakes, dreamy snowy mint background, soft fairy lights.
TOP MIDDLE - deep warm claret, plum and amber. A single glowing old-fashioned copper lantern on a bakery window sill, a sprig of evergreen with red berries close to it and a soft golden snowy village out of focus behind blue night glass.
TOP RIGHT - blush peach, buttercream and apricot. A charming small upright honey-wood piano, iconic white and black keys clearly visible, by a bright sunlit window, little pink blossoms in a vase on the top, gentle morning rays through cream curtains.
BOTTOM LEFT - honey gold and fresh leaf green. A caramel acoustic classical guitar with a round dark sound hole leaning diagonally against a straw bale beside a narrow country path through a golden wheat field, sunlit blue sky. Show the guitar body prominently.
BOTTOM MIDDLE - warm cafe mocha with deep sage teal accents. A cozy large glazed deep teal ceramic cup of milky coffee with crisp white heart latte art on a matching saucer, next to a tiny buttery croissant. Elegant three-quarter view slightly from above, blurred amber cafe lights.
BOTTOM RIGHT - periwinkle, lavender and midnight indigo. Dreamy large luminous pale yellow crescent moon nestled in fluffy felt clouds in a soft blue lilac twilight sky, three tiny golden stars, faint mist.
Keep motifs large, beautifully legible and centered. Gridded texture sprite sheet only. No extra rows or columns, no text or signs.
```

## Spring.png

参考图为 spring-market。

```text
Use case: precise object edit for a native Mac app scene. Produce the pristine unoccupied background plate of this exact illustration for layering separate sprites over it. ONE edge to edge 16:10 high resolution 2560x1600 still. Preserve this camera framing, subject scale, position of original bakery cart in the left 55%, and beautiful warm plush handcrafted miniature town style precisely, retaining the optical depth, highly detailed textures, glistening highlights and the entire lovely street on the right.
ERASE the entire timer UI on the right, all digits, icons, buttons and rectangles, reconstruct the scenery naturally. Remove all TEXT from the large top wooden sign but keep a wide perfectly blank clear wood center for later typesetting, keep the carved loaf above. No words or letters anywhere.
REMOVE every animal, person, character and customer on the picture. Leave the street empty. Remove ALL countertop baskets, ALL visible baked goods, bags, tools and animals from the cart. The bare clean counter is absolutely essential. Keep the original checkered cloth neatly spread flat on the long empty wooden countertop. Reconstruct the wood shelves inside the shaded kiosk softly out of focus with a few small glass jars of kitchen ingredients, absolutely no characters or food. Leave a wide usable empty opening inside the stand for overlaying two bakers later. Keep overhead lightbulbs, flowers, foliage, the spoked wheel, stall, empty counter exactly at the same scale and distance. Keep full animation space behind the table. No new objects around the countertop, no changes to the lens. No outlines, no collage, no text. Springtime mint awning, front left bicycle, dappled sunlit cobbles and clocktower, preserve greenery where timer was. Preserve the fountain.
```

## Evening.png

参考图为 evening-market。

```text
Use case: precise object edit for a native Mac app scene. Produce the pristine unoccupied background plate of this exact illustration for layering separate sprites over it. ONE edge to edge 16:10 high resolution 2560x1600 still. Preserve this camera framing, subject scale, position of original bakery cart in the left 55%, and beautiful warm plush handcrafted miniature town style precisely, retaining the optical depth, highly detailed textures, glistening highlights and the entire lovely street on the right.
ERASE the entire timer UI on the right, all digits, icons, buttons and rectangles, reconstruct the scenery naturally. Remove all TEXT from the large top wooden sign but keep a wide perfectly blank clear wood center for later typesetting, keep the carved loaf above. No words or letters anywhere.
REMOVE every animal, person, character and customer on the picture. Leave the street empty. Remove ALL countertop baskets, ALL visible baked goods, bags, tools and animals from the cart. The bare clean counter is absolutely essential. Keep the original checkered cloth neatly spread flat on the long empty wooden countertop. Reconstruct the wood shelves inside the shaded kiosk softly out of focus with a few small glass jars of kitchen ingredients, absolutely no characters or food. Leave a wide usable empty opening inside the stand for overlaying two bakers later. Keep overhead lightbulbs, flowers, foliage, the spoked wheel, stall, empty counter exactly at the same scale and distance. Keep full animation space behind the table. No new objects around the countertop, no changes to the lens. No outlines, no collage, no text. Keep the original burnt orange and cream canopy, luminous fairy bulbs, beautiful rainy cobble reflections, indigo mountains, dusky pink-blue sky with moon, flowers, bridge and street lamplights on the right. KEEP the little curled-up sleeping black cat on its crate under the cart at the lower left. Keep red gingham tablecloth on the completely bare wooden counter. No UI. No letters. Blank wooden sign.
```

## Tomato.png

参考图为 spring-market。

```text
Use case: stylized-concept. This is a production SPRITE SHEET of key poses for a single original toy fox. Use the uploaded artwork as identity, texture and camera reference. Isolate ONLY the ORIGINAL little copper plush fox baker. Match the soft fuzzy 3D miniature plush toy finish, round shiny dark bead eyes, fluffy cream cheeks, small dark nose, cream shirt, denim blue apron embroidered with golden wheat sprig, tiny yellow dotted neckerchief and big white-tipped bushy tail behind and to the LEFT, sweet smiling expression. Maintain daylight and lovely fine hairs. Baked-in warm soft highlight from the upper right.
EXACTLY NINE isolated versions of this one identical character on ONE SQUARE 2048x2048 transparent PNG canvas. Strictly aligned equally sized 3 columns by 3 rows invisible grid. One whole FOX baker waist-up in each cell, no legs, consistent scale and placement, same face and clothes. Complete ears and tail contained inside each cell with visible air on all sides; all poses separated by transparent gutters. The camera stays locked to a 3/4 front view, facing slightly to the RIGHT as in the reference. Head, expression, arm and tongs naturally change pose as follows.
ROW ONE: 1. smiling attendant, looks a little to the right, paws by sides, NO tools. 2. standing in same spot eyes closed with a soft smile, NO tools. 3. eyes open, alert, holds a small pair of metal bread TONGS by the handle near chest, empty tips pointing downwards.
ROW TWO: 4. head tipped down, reaching out with EMPTY steel tongs. 5. deeper leaning over, empty steel tongs in one paw stretching down LOW to grab an imaginary item just below waist level, no food. 6. begins to rise, looking at the tips of the empty tongs near his belly.
ROW THREE: 7. raises tongs, angled toward the RIGHT almost horizontal looking pleased. 8. reaching with tongs down to the RIGHT, about to set down something invisible. 9. no tongs, smiling happily and waving with one raised paw.
Only the single plush fox repeated nine times. Absolutely NO other character, NO background, no surroundings or surface, NO text, numbers, outlines, shadows on the ground, NO borders or cell lines. VERY important: the tongs are EMPTY in every pose. ABSOLUTELY NO BREAD. Only foxes and tongs in a tidy 3x3 grid, transparent alpha cutouts.
```

## FoxTail.png

参考图为 Tomato。

```text
Use case: edit a production sprite sheet of a sweet original toy bakery fox for natural movement. Preserve exactly the character design, bead eyes, fluffy fur, bright fabric, golden wheat embroidery, tail and lighting, angle and scale of image one. Replace poses. Output one square PNG sprite sheet of 3x3 waist-up plush toy foxes on a transparent background. Ample transparent margins on all cell edges. No other characters. NO FOOD, no props other than the empty silver tongs. No labels or numbers, no gridlines. Locked fixed camera. In each, head width, shoulder height and body position are consistent within their cell, slightly facing right in 3/4, tail ALWAYS fluffy with cream tip behind him on LEFT of cell.
Top row: three new subtle resting poses with eyes open, mouth closed smiling, no tongs, paws tucked at side. The fox body is at EXACTLY the same place in all 3 sprites. Variation only in the BIG TAIL: first idle fox tail lowered horizontal on left, second raised tail at shoulder height, third tail raised high, higher than his head. Tail must visibly move across these three poses.
Second row: The fox is about to pick up bread, leans over the front of the invisible counter, eyes focusing down. He is holding a short pair of empty silver metal bakery tongs in his right hand, pointing them to the LEFT: cell 4, in front of chest pointing diagonally bottom LEFT. Cell 5: dips his head and leans to left, empty tongs reaching down far to the bottom LEFT of cell to pick up an item on invisible table. Cell 6: raises the tongs over left side, eyes excited.
Third row: He is now reaching far to his RIGHT holding the metal tongs. 7: stretching out the tongs diagonally down to the right. 8: stretching down more, the tongs clamping down to LOWER RIGHT of cell close to the floor. 9: looking to right lifting them up and out, extended strongly to the right. Tongs are always empty. No floor, no table, no color fringe, no ground shadow. Nine separate cells, never overlap.
```

## Bunny.png

参考图为 spring-market。

```text
Use case: stylized-concept. A PRODUCTION 3x3 SPRITE SHEET. Match the uploaded plush picture story. Isolate ONLY the original warm ivory lop eared bunny baker from the scene. No fox, no customers, no table, no booth, no scenery. Just one bunny repeated nine times. Keep her real fuzzy micro plush fur, pink cheek blush, dark black tiny round glossy bead eyes with bright glints, tiny pink nose and smile, red gingham kerchief and sunny buttery yellow bakery pinafore with tiny heart pocket and puffy ivory sleeves. Maintain warm sunny light from the upper right. Authentic miniature toy aesthetic, very high quality like photo, no illustration lines.
EXACTLY 9 WAIST UP poses on ONE transparent SQUARE PNG sheet. Perfectly aligned invisible THREE columns and THREE rows grid, one bunny in every cell. Each sprite must have ample transparent breathing room around ALL sides and a generous gutter. Keep both ears and extremities in frame with the head size and waistline at the same position for each pose. Keep the camera fixed, every single pose is in a frontal 3/4 view facing slightly RIGHT, same clothes and dimensions. No legs. Row sequence, from left to right:
ROW 1: (1) waiting happily, eyes open, paws resting by belly. (2) same pose and eyes shut smiling relaxed peacefully. (3) smiles warmly and raises one paw high waving hello to customer.
ROW 2: (4) both paws near chest, mouth open and eyes open having a conversation, (5) tilts her head listening warmly to someone, little closed smile. (6) looking down and to her left reaching down for bread with one paw, empty.
ROW 3: (7) looking down, holds the rim of an OPEN brown kraft paper bread bag with a little dark brown wheat sprig logo in front of her at belly height. NO bread in bag. (8) hands the same little closed folded brown kraft paper bag with wheat sprig motif toward an imaginary customer on the RIGHT with both paws extended OUT to the RIGHT. Folded paper bag fully visible at right. (9) no paper bag. Holds up ONE small gold coin in paw, smiles.
Every cell shows ONLY this same very cute bunny, no other characters. NO captions, no words, no dividers, no floor shadows. No background, genuine transparent alpha.
```

## Goods.png

参考图为 spring-market。

```text
Use case: illustration-story. A clean PNG atlas of NINE beautiful small isometric bakery props, evenly distributed in an invisible 3 columns x 3 rows grid with no labels, on a TRANSPARENT background. Match materials, miniatures and lighting of reference image; these are individual cutouts to be placed in that scene. High end tactile realistic handcrafted toy look with incredible detail, tiny crumb textures, gleaming natural materials, subtle light from upper right. Front-facing objects, seen from slightly above (same as counter of reference, about 18 degrees, NO top down). Each cell contains ONLY ONE OBJECT, centered nicely with space around it, generous transparent gutters, separated. Square output. Make the items as large as possible inside their cells.
TOP ROW three single baked goods: 1. a single thin soft baked glossy dark orange salted heart-shape pretzel, front facing. 2. Single golden flaky coiled butter croissant lying horizontal. 3. One small French baguette with pretty diagonal scoring, at a diagonal.
MIDDLE ROW: 4. one EMPTY shallow woven oval wicker bread display basket, open top, viewed somewhat from above, light brown, no handle, no contents, red and ivory gingham cloth neatly folded inside, smooth straight-on front edge, proportions about 2.4 x wider than tall, visible inside. 5. one totally empty low flat rectangular rimmed wooden bakery tray with white parchment lining, wide and shallow. 6. A small closed upright folded-top brown kraft paper takeaway bag with little dark wheat sprig logo stamped at center.
BOTTOM ROW: 7. a single small shiny gold coin embossed with a heart, almost front-on. 8. An adorable mint ceramic teacup on saucer. 9. A brass vintage counter service bell with a button on top.
No words, no letters or digits, no other objects, NO ANIMALS or scenery or table. Do not combine items. No cast shadow. Make a professional production atlas of 9 isolated individual photo-real miniatures. Alpha cutout with no stroke and no frames.
```

## Visitors.png

参考图为 spring-market, evening-market。

```text
Use case: illustration-story. Production key poses for the ANIMAL CUSTOMERS in a plush miniature bakery app. Match the furry toy customers shown in the supplied art. Render ONE transparent sprite sheet with a strict invisible grid of 3 columns × 4 rows, 12 different isolated full body animal poses in total. Portrait aspect 3:4. Every row shows ONE unique animal in 3 poses. Every one is in profile facing LEFT with its nose to the LEFT. Clean transparent background, full body from head to little feet. The 12 separate characters all of the same SIZE within their respective invisible cells with transparent space on all sides, neatly sorted by species per ROW. Exactly three poses per row, aligned to the same baseline in that row. No other objects, no letters or type, no cell outlines, no cast shadows outside silhouette.
CHARACTERS:
Row one: same soft warm brown teddy bear cub wearing a little cream sweater & blue denim overalls like the customer in image 1, three times.
Row two: same small cute yellow duckling, orange beak, white sailor hat, little navy and white sailor collar like in image 1, three times.
Row three: same grey baby raccoon with dark eye patches and striped tail in a mint green shirt like image 1, three times.
Row four: same tiny hedgehog customer in a simple mustard raincoat from image 2, three times.
POSES:
Column one: walking to the left, side profile looking a little upwards towards the left, first foot FORWARD a tiny step, both arms beside body.
Column two: same size, takes a second step towards the LEFT, other foot forward, one paw swinging forward, happy slight smile.
Column three: same character in profile facing the LEFT, at counter, looks up and extends both empty paws high up and out to the LEFT ready to receive a paper bag, no objects held.
Very cute cozy fluffy handcrafted plush, attractively round and compact short bodies. Soft but defined real 3D plush fibres, stitched detailed fabrics, tiny bead eyes with highlights, peach cheeks, warm directional light from upper right. They are all standing upright on two legs. Avoid floating accessories or random props. No shopkeepers, no stall or food. No outline graphics. True transparency.
```

## Shopping.png

参考图为 Visitors。

```text
Use case: image edit for SPRITE SHEET of the SAME CHARACTERS in alternative poses. Image one is a transparent sheet of 12 plush characters in 3 columns × 4 rows for a bakery app. Recreate the same sheet with the following changed ACTIONS ONLY. Preserve the same original toy, clothing, detailed materials, proportion, size, warm lighting, orientation looking up to the LEFT, on transparent alpha background same layout with no shadows. Row 1 = teddy bear cub wearing little blue dungarees; row 2 yellow sailor duckling with sailor hat; row 3 raccoon green sweater with floral tote; row 4 hedgehog mustard raincoat. EXACTLY same cute characters in 3 distinct poses per row. No other objects, words or text. 3:4 tall image.
FIRST COLUMN ALL FOUR: waiting patiently standing still with their two feet planted firmly on ground next to each other looking up and to their left, a happy sweet smile, no bag, empty paws resting by their sides.
SECOND COLUMN ALL FOUR: hold a small single shiny gold coin up high in their LEFT outstretched PAW just in front of face as if about to pay the shopkeeper. No bag.
THIRD COLUMN ALL FOUR: walking away happily to the left with a small brown folded kraft pastry takeaway paper bag stamped with a dark wheat sprig on the paper, carried in their front paw slightly in front of belly. Each holds only one bag so it is clear. Don't cut off bag or feet. Keep characters cleanly separated, no touching other characters. Only 12 character cutouts on true transparent background. NO captions.
```

## Teatime.png

参考图为 spring-market。

```text
Use case: stylized-concept. A SPRITE SHEET with four lovable handcrafted plush characters. Isolate just the two original soft baby bakers from this reference picture. Real dimensional fur, warm afternoon light from upper right, stitched fabric, gentle faces. Perfectly preserve the two vendors' appearances in the reference. Square canvas 2 columns by 2 rows GRID with 4 separate characters one per cell. Invisible grid, transparent alpha background, no rules, no labels, no outline, no windows. Waist UP, body neatly ends below apron pocket, no feet, no table, no other objects apart from tea. Both ears and tail fully visible within respective cell with transparent space at all sides.
TOP LEFT, the copper fox in a blue denim apron with embroidered wheat and a yellow polka dot scarf from this picture with a cream tipped fluffy tail behind him, is enjoying a little time off. In three-quarter profile looking gently to the right, he holds a mint teacup between his paws at his chest and is smiling warmly, eyes open.
TOP RIGHT same identical fox with eyes closed taking a sip of his mint tea, raised to his mouth.
BOTTOM LEFT, the ivory plush lop-eared rabbit in a red gingham handkerchief bonnet and yellow apron, holding a small soft pastel blue open book in her paws, reading with happy eyes open, cozy relaxing posture, looking up a little toward the fox on her left.
BOTTOM RIGHT, exactly same bunny, enjoying a nap with her eyes closed happy, head cocked peacefully, still holding her open book, same position.
NO OTHER CHARACTERS. Four carefully separated poses. Every pose of each character must be identical in proportions, costume, scale, position relative to cell and lighting. Transparent. Do not draw background or connecting lines.
```

## StudyCard.png

参考图为 spring-market。

```text
Use case: promotional illustration. Make ONE full-bleed SQUARE illustration with no UI overlay. Inspired by this reference's handcrafted darling plush toy patisserie world. It is a custom art scene for the home screen of a focus timer. No text, no time, no lettering, no app, no type, no flat graphics. Preserve luxury stop-motion miniature photography, incredibly delicate soft individual fur fibers on plush, tiny glossy black bead eyes, sculpted forms, warm blush on cheeks, stitched fabrics, subtle shallow depth of field bokeh. Art-directed cozy Japanese stationery motif. Beautiful gentle elegant palette. CRITICAL COMPOSITION: the upper 32 percent of the picture is a seamless empty area of very light pastel air, subject in the LOWER two thirds, nothing at all in the top third except softly lit sky that fades smoothly into the background. Entire square visible no vignette, no frame. The lovely toy is the hero and occupies foreground in clear focus. This picture features only the original cinnamon orange fox baker with his ivory big cheeks, apricot inner ears, denim blue overalls with little gold wheat sprig and yellow dotted necktie like the fox in the reference. No other animals. Wide sunlit view of the FOX SITTING STUDYING AT HIS LITTLE WOODEN DESK OUTSIDE THE BAKERY under an apricot sky with puffy clouds. He's tucked happily behind the desk in the lower middle, right paw holding a pencil and gently taking notes in an open notebook, looking down, small smile with tongue out, fluffy tail curled around his side, legs under desk. A couple of tiny hardcover books and a croissant by a cup on the desk. Daisies, little blurry greenery at lower edge. A little blurred pastoral bakery roof far away. Light creamy warm honey tones, afternoon buttery gold sunlight from left. Top 32% empty luminous very light cream peach sky. THE TIP OF THE FOX EARS MUST BE BELOW 1/3 OF THE HEIGHT OF THE WHOLE IMAGE. His adorable round face and notebook should be a nice large size.
```

## RestCard.png

参考图为 spring-market。

```text
Use case: promotional illustration. Make ONE full-bleed SQUARE illustration with no UI overlay. Inspired by this reference's handcrafted darling plush toy patisserie world. It is a custom art scene for the home screen of a focus timer. No text, no time, no lettering, no app, no type, no flat graphics. Preserve luxury stop-motion miniature photography, incredibly delicate soft individual fur fibers on plush, tiny glossy black bead eyes, sculpted forms, warm blush on cheeks, stitched fabrics, subtle shallow depth of field bokeh. Art-directed cozy Japanese stationery motif. Beautiful gentle elegant palette. CRITICAL COMPOSITION: the upper 32 percent of the picture is a seamless empty area of very light pastel air, subject in the LOWER two thirds, nothing at all in the top third except softly lit sky that fades smoothly into the background. Entire square visible no vignette, no frame. The lovely toy is the hero and occupies foreground in clear focus. This picture features only the original adorable warm ivory lop-eared bunny with her red gingham kerchief and butter yellow apron from the reference and tiny pink nose, gentle blush. No other animals. A PAUSE IN THE MEADOW, the bunny with a serene closed-eye smile is lying back in a soft sage mint and white striped hammock lined with a cream eyelet knit blanket, drifting asleep with her head resting on a tiny mint cushion, paws around a tiny brown teddy bear toy, soft ears drooping, a tiny blue open book and two wildflowers tucked at the edge of hammock. Graceful curved scene. The hammock swings low across the frame, a few scattered field daisies in the lower foreground. A tiny softly defocused village across the hills, gently lit turquoise pale sky with hints of soft clouds. Top 32 percent of the whole picture is very bright airy PALE MINT sky. The cute bunny's face is big and near the center, just below the midpoint of the canvas. THE TIP OF HER HEAD IS BELOW 1/3 OF THE HEIGHT OF THE WHOLE PICTURE. A cool mint atmosphere, luminous and soothing, bright gentle sunlight on her fur. Keep warm white fur in focus.
```

## AppIcon.png

参考图为 spring-market。

```text
Use case: logo-brand. Create one beautifully legible iconic rounded macOS application icon based on this illustration. ONLY an icon, a soft teal mint-green dimensional rounded squircle tile seen perfectly front on, centered and large with generous transparent exterior margins, stylized sculpted silhouette of a cute baby orange fox head wearing a golden croissant on its head like a hat. One small green leaf on top. Tiny glossy dark eyes, adorable big cream cheeks, round triangular ears, tiny dark brown nose and smile, pale rosy details, frosted tactile soft fur, plush toy character recognizable as the fox from this reference. Make large graphic forms, delightful readable even as a very small icon, beautiful clean rounded padded corners, gentle studio bounce and high highlights, high visual contrast. Icon centered with even small transparent margin around it. No numbers, no text, no mascots other than the fox. True transparent alpha outside the rounded mint tile. No frame. Square canvas.
```

## BunnyService.png

参考图为 Bunny。

```text
Use case: production animation key pose asset sheet refinement. Edit the uploaded sprite sheet for a little plush ivory lop-eared rabbit working in a bakery. Keep EXACTLY the same charming character, lighting, facial features, red gingham headscarf, cream jumper, honey yellow apron, delicate white embroidery and very tactile fuzzy details. New poses for a sequential single action. Return a square transparent PNG, strict invisible grid of THREE columns, THREE rows, 9 distinct fully isolated waist-up sprites, always the same size, identical camera shape and consistent head size and waist baseline as the input. Characters never touch each other, leave transparent margins. Facing slightly to our RIGHT in three-quarter view, no floor or shadows. No table, no food or other characters. All paper bags are identical little brown bakery bags with one small dark brown diagonal wheat motif just like in the input, width about 1/3 of the cell. Well-defined shiny, happy onyx eyes in every frame except the last.
ROW 1. All three progressively looking down at the bag. (1) Lifting a FLAT folded paper bag from below with both paws at waist. (2) Holding an upright half-open paper bag, gently spreading the top edges. (3) Fully open empty bag, one paw on the edge, other reaching down in front to pick up invisible bread.
ROW 2. (4) Same open brown paper bag held low near belly, rabbit leans down and puts one paw just INSIDE bag to arrange contents. (5) She presses together the top of the bag with both paws to begin to seal it. (6) She presses and folds over the top edge of the now sealed paper bag with both paws, beaming.
ROW 3. (7) Her empty paws are extended LOW forward toward our bottom-right, both reaching out for the customer's small single gold coin at waist level, NO BAG. (8) Carrying a CLOSED filled brown paper bag, with folded-over edge and little dark wheat logo, in both paws close to chest ready to pass it forward, NO COIN. (9) The staff member leans out, both paws outstretched towards BOTTOM RIGHT and down offering the SAME CLOSED bag to a smaller customer who is out of the picture. Sweet closed eyes with a smile. Keep all bag props inside their cells.
No gridlines, no background, no panel borders, no words, no badges other than the brown wheat motif on each bag. STRICTLY SEPARATE ALL 9 images with transparent gutters and ensure the whole rabbit is contained within each cell leaving air all around. Use transparent alpha, identical style to input.
```

## WalkTops.png

参考图为 Shopping 与 Visitors。

```text
Use case: asset production for a native app. Edit the uploaded portrait-oriented 3 columns by 4 rows transparent sprite sheets. Match their original gorgeous fluffy handcrafted miniature plush animal identities and tissue-soft textures exactly. FIRST IMAGE defines spacing, character proportions, and outfits. SECOND IMAGE shows how the arms swing while walking. Produce a transparent PNG with 12 cutout UPPER-BODY sprites in an invisible 3 columns x 4 rows grid. These are toy puppet PARTS, the feet are animated separately! ALL sprites must end cleanly with a ROUND CLOSED BOTTOM just below shirt hem or rounded plush belly, NO LEGS, NO FEET, no stumps sticking out, no shoes. Preserve the full head and ears and tail in every cell. Generous transparent air between rows and columns. For each row, keep the heads, torso position, size, direction, face and lighting IDENTICAL between the three cells except the specified changes in the arms. All are walking towards OUR LEFT in profile, eyes looking forward toward our left, camera locked. Soft smile, no excessive looking up.
ROW 1: teddy bear in denim blue short overalls, cream sweater, stops at rounded denim hips with no legs or feet. ROW 2: white sailor duckling, rounded fluffy bottom, wing arms, NO ORANGE FEET. ROW 3: raccoon in green knit sweater with striped tail, rounded end at sweater hem, NO legs, no additional tote. ROW 4: tiny hedgehog in yellow raincoat, ends at bottom of coat, NO boots, NO legs.
EACH row shows the same three arm poses. COLUMN 1: front arm swings back slightly to our RIGHT, far arm swings forward to our LEFT, EMPTY hands. COLUMN 2: front arm swings FORWARD a little to our LEFT, far arm swings back, empty hands. Keep head perfectly registered with column one. COLUMN 3: holding the same sealed bakery paper bag in both paws with a little brown wheat motif as on the first image, no other bags. All bottoms have a softly rounded silhouette. These will be assembled with separate feet by an animator, so NO feet, NO LEGS. No background or ground at all. No labels or text, no numbers, no borders, no grid lines, no extra props. Each of the twelve torso parts MUST have generous transparent air around it. Beautiful individual plush fibers as in the reference.
```

## Footsteps.png

参考图为 Shopping。

```text
Use case: transparent sprite parts for a stop-motion miniature plush animal animation. Use the uploaded sprite sheet ONLY as a reference for the feet, boot and fur materials and colors. Now create a new exact 4 ROW x 3 COLUMN layout of ONLY the DETACHED plush toy short LEG + FOOT PARTS. Render twelve separate ISOLATED single small plush toy leg-and-foot parts, one per cell, no creatures, NO bodies, NO heads. EACH cell shows exactly ONE FOOT attached to ONE short leg that ends in rounded soft fabric. Each tiny foot is seen SIDEWAYS with toe pointing LEFT in profile, lit consistently from upper left. The parts will be layered behind the stuffed animals later. Keep ample empty transparent space between parts in both directions.
Top row: three separate individual warm cinnamon brown fuzzy teddy bear toy legs with short dark denim trouser cuff stitched with gold thread at the TOP, and a round brown furry toe at left like a little foot in the reference.
Second row: three separate warm glossy orange duck webbed feet, each with a short sturdy orange ankle at the back of the foot. Chunky and adorable.
Third row: three separate short stubby heather brown & grey fuzzy raccoon plush feet with grey-brown fuzzy shin above, each exactly the raccoon's fur color, dark toe pointing left.
Fourth row: three separate single glossy caramel brown rain boots, one boot per cell, each with a little cuff, a tiny bit of plush tan shin above, soles with fine grooves and toes pointing LEFT like the miniature hedgehog's boots in the reference.
In EACH row there are exactly three individual variants of the same SINGLE part at different moments from a side-view walk cycle: left column rests flat on the ground (no visible ground) with shaft vertical. Middle column heel raised slightly, toe pointing down (toe-off). Right column pushed forward toe angled up a little with heel down, showing the sole edge slightly (heel strike). Never draw pairs. Entire leg and foot props completely inside each cell, lots of transparent padding between cells, no text or dividing lines, no cast shadows. Portrait image RGBA transparent background. Only 12 individual feet visible. Beautiful plush miniature photography matching reference hand-crafted surface materials and lighting.
```

## Greetings.png

参考图为 WalkTops。

```text
Use case: matching sprite character sheet for a charming native app. Edit the uploaded 3 by 4 plush customer puppet-parts sheet. Preserve its FOUR rows of THREE cells in exact registration, identical animal designs, scale, side profile looking toward OUR LEFT, position within the cell, plush texture, expression, outfits, light and colors. All 12 are only UPPER-BODY sprites with the same ROUNDED BOTTOM, no legs or feet. Transparent alpha background.
CHANGE ALL PAWS TO THE NEW POSITIONS BELOW and REMOVE ALL PROPS including paper bags. NO BAGS, no tote, no coins. Focus on the camera-near arm, the arm on top of the torso currently hanging back toward the right, that arm must change in every pose.
FIRST COLUMN: the close arm swings strongly IN FRONT across the chest, reaching toward our LEFT toward the direction they are looking, the far arm now swings behind the back toward our right. The nearest cuff is BELOW THE CHIN, extended to the left, not behind the body. As if reaching out to shake hands.
SECOND COLUMN: resting for a moment with both arms hanging DOWN at sides, eyes closed in a sweet peaceful smile, smelling freshly baked bread, chin tips up a little.
THIRD COLUMN: both empty paws (or wings) raised high and outstretched toward our LEFT at face level, open eyes, looking up with excitement, eager to receive an item which has not yet been handed over. No other items in any cells.
Row 1 brown teddy in denim overalls with cream sleeves, row 2 white duck sailor with wings, row 3 raccoon in sage sweater, row 4 hedgehog in yellow raincoat. Keep exactly the same portrait sheet composition and character proportions with ample TRANSPARENT space between them. No props. No text, no lettering, no frame, no rows/dividing marks, no background, no ground shadows. No visible shoes or legs. Look like miniature plush toys with soft upper-left light.
```

## Puppets.png

参考图为 WalkTops。步行的前后摆臂绕肩部锚点转动，步幅由行人走过的距离决定。中列的第二个锚点标记掌心，供递硬币和接袋使用。

```text
Use case: edit production assets for a tiny toy bakery for an animator. Please make a transparent sprite sheet of SEPARATED puppet parts to animate the swinging arms of the four uploaded miniature toy animals. Keep the same portrait 3 column by 4 row layout but replace content of each cell as follows. Maintain the exact plush fabric lighting, sizes, identity, stitching detail, warm color and costumes of the reference. Treat this as a clean toy assembly diagram without words.
LEFT COLUMN (cells 1,4,7,10): the same four adorable stuffed toy heads attached to their round stuffed torsos, LOOKING TO THE LEFT smiling softly. Keep their soft tails, rounded bottoms and full heads. Remove BOTH arms and feet and do not show sleeves attached; the sides of the tummy are smooth and seamless and look like an unfinished plushie toy onto which we can attach separate plush arms. NO arms, no shoulder seams or sockets or stitches. In the left column there are exactly four toys, one in each row.
MIDDLE COLUMN (cells 2,5,8,11): JUST ONE detached toy arm part of the toy of that row, with the correct matching SLEEVE FABRIC including the nice matching knitted cuffs and rounded furry P A W at the end. A straight plush toy arm viewed in SIDE VIEW oriented VERTICALLY with the soft round shoulder at the top and plush hand at the BOTTOM. No body, no faces here, only one arm per cell, designed to exactly match the toy to the left. In duck row this is a single fluffy cream colored vertical duck wing, no sleeve.
RIGHT COLUMN (cells 3,6,9,12): just one matching arm piece with a little bend in elbow, angled 20 degrees down and toward our LEFT, matching the same toy character. No bodies, no faces.
Row one: teddy bear in denim overalls and cream sweater. Each arm part has the cream knitted fabric sleeve with a brown teddy paw. Row two: sailor duckling, separate fluffy ivory wing parts. Row three: raccoon with stripe tail in green knit sweater and matching green long sleeves with brown furry paws. Row four: hedgehog in yellow coat; each arm part has a yellow coat sleeve and a little beige paw.
Strict grid, each part complete with plenty of transparent padding all around, only 4 faces in the image all in the LEFT column. NO HANDHELD PROPS NO BAGS NO LEGS NO FEET. Transparent alpha PNG, no text, labels, cell outlines, cast shadows or background.
```

## Notices.png

参考图为 Tomato 与 Bunny。

```text
Use case: art for two charming macOS app notices for TinyShift. Create ONE wide landscape transparent PNG, two EQUAL HALVES side by side with two independent, isolated, large, meticulously detailed character cutouts, each exactly contained in their own square half with a clear transparent gutter. Use the uploaded toy fox and bunny sprite sheets as identity, material and costume references. This time render a single beautiful pose per character. High-end miniature handcrafted plush collectible, soft velvety hairs and fuzzy silhouettes, embroidered cloth details with the same warm sunlit soft light as the references. No ground or table, true transparent alpha.
LEFT HALF: Only one lovely original little orange plush bakery fox with the same cream muzzle, fluffy white-tipped orange tail, denim blue apron with golden wheat embroidery, off-white sweater, yellow polka dot neckerchief. Waist-up, turned almost to the viewer, head COCKED inquisitively to one side, one eyebrow raised, big round curious glossy brown eyes looking at us, tiny rounded surprised open mouth in a little 'o', one furry paw on cheek, other paw turned up as if asking 'really?'. ONE small dimensional sunny honey-gold felt question mark floating a little above and to the right of his head within the left half. Warmly puzzled, never scolding.
RIGHT HALF: Only one little cream plush lop-eared bakery bunny with red gingham head scarf, white jumper and warm yellow apron. Facing the viewer with sweet expectant sparkly eyes and very rosy cheeks. Bunny struggling adorably to hug a big glorious armful of fresh golden bread, balanced up to her chin. A croissant, a heart pretzel, a little baguette and fluffy round bread rolls, toasty and appetizing, in her own arms with both paws wrapped around the pile. Happy, hopeful, tiny open smile. Her face and ears fully visible. Waist-up. A few tiny star-like golden felt twinkles just by her right ear.
Match the reference character faces as closely as possible. Characters similar scale with waist baselines aligned. Keep all art inside the canvas and don't cut off either ear. Fully transparent margin around BOTH silhouettes. No other backgrounds, no white sticker edges, no rectangular board, no readable words or letters, no watermark. Exactly two characters horizontally separated on one transparent image.
```

## StreetGaze.png

参考图为 Puppets 与 WalkTops。前两列附加眼睛锚点。载入时只取第二列眼睛周围的 38 × 38 像素，柔化边缘后用于眨眼。

```text
Use case: a professional sprite sheet revision. Repaint the uploaded handmade plush animal character parts for a natural walking posture. The IMPORTANT CHANGE is HEAD ANGLE: every little animal in the input was looking too high up. Lower the head and rotate the snout DOWN to a normal relaxed horizontal level facing to the LEFT of the frame, a tiny bit toward the viewer. Every nose tip, beak tip and chin must appear clearly BELOW its eye. Ears on top of head. Eyes looking at a path straight ahead, not at the ceiling. Heads should be tilted slightly FORWARD. Mouth gently CLOSED and content. No upward gaze at all.
Create twelve isolated high quality RGBA transparent sprites, portrait canvas arranged in exactly the same 3 columns × 4 rows alignment as the reference, no extra objects, no lines. The same adorable miniature handmade plush toy characters reappear. These are torso pieces ending at a rounded fabric hem like in the uploaded sheets; each contains a head and clothed torso, no legs, no visible feet. All heads in a left-facing side view. Maintain exactly the material, fine plush toy fur texture, character colors, costume details, lighting and size in the input.
COLUMN 1: Copy the heads, tails and ARMLESS toy torsos in the LEFT COLUMN of the FIRST reference; change head angle drastically to level with eyes slightly DOWNCAST toward the ground ahead, little snout visibly BELOW the eye. NO ARMS or paws, because animator adds them separately.
COLUMN 2: same armless toy torso and SAME level relaxed gaze with chin slightly DOWN, but both eyes closed in a soft natural walking blink. No arms.
COLUMN 3: Match the same toy HOLDING the folded kraft paper bag with brown wheat logo with BOTH paws exactly as in the last column of the SECOND reference. Lower the tilted up head and change gaze to slightly downward and forward BELOW the horizon toward their own bag. OPEN eyes.
ROWS: one - brown teddy bear with cute ears, denim overalls, white sweater. two - little white duckling with blue and cream sailor hat and collar, beak points slightly down. three - little raccoon with dark mask, sage green cable-knit sweater, striped tail, dark nose at bottom left of face. four - little brown hedgehog in yellow raincoat, nose below eye, eyes looking left at the road.
Keep all twelve sprites totally separate including tails, evenly spaced and with generous padding between cells. Fully transparent PNG alpha, no floors or shadows, no drawings or labels. ONLY heads with their torsos, no extra body parts. Ensure ALL noses, snouts and beaks are DEFINITELY LOWER THAN THE EYE LINE and faces angle DOWN and LEFT.
```

## FoxCarry.png

参考图为 Tomato。

```text
Use case: a precise professional animation sprite atlas for TinyShift. Create a transparent cutout contact sheet with exactly SIX closely related drawings of the same little plush toy fox in the reference. 3 equal columns by 2 equal rows of SQUARE cells on a landscape canvas (aspect ratio 3:2). Each has clear transparent margins. No panels or text. The drawings are successive frames of a gentle one-second movement. Reuse the exact design, proportions, soft warm lighting, tonal values and fuzzy textures of this original miniature orange fox plush. Cream knitted shirt, dark denim apron embroidered with gold wheat, mustard scarf with white dots, large white tipped orange tail to the left. Waist-up only, always facing three-quarters screen RIGHT. Keep ears, tips and tail inside each cell. Each pose has the same natural open dark eyes, soft shy smile, nose tilted slightly down, cheeks warm, looking at the tongs.
THE MOTION. The fox reaches to place a pastry on a tray off-screen right with metal bread tongs. In ALL six poses the SAME near arm (on the viewer's LEFT side of the fox, as in the bottom left and bottom middle reference poses) reaches across the front of the apron toward screen RIGHT. The one visible near paw holds ONE pair of straight shiny tongs in each frame. Small scalloped tong jaws close together. The far paw is relaxed hanging by the fox's outer right hip. Do not swap hands. Do not draw any food or tray.
TOP ROW LEFT TO RIGHT, three stages of LIFT: (1) fox head inclined toward its work, tongs angled down and right at 45 degrees like middle left of reference; (2) elbow raised slightly, near paw at mid apron, holding tongs almost level but angled down by 15 degrees, jaws EMPTY; (3) fox straightens a little, near paw lifts the tongs until level and horizontal at chest height pointing right. Far paw still hanging down.
BOTTOM ROW LEFT TO RIGHT, three stages of PLACING: (4) fox leaning to screen right, reaches further out across chest with near arm, long horizontal tongs sticking OUT BEYOND the silhouette on the right; (5) still leaning, tongs now tilted down-right by 25 degrees, full arm extension to the right clearly past the edge of the apron; (6) looking DOWN, still reaching right across the apron, lowers tongs diagonally down to 50 degrees with EMPTY tips near hem of apron far on the right.
No counter, no props except the metal tongs in the near hand. No legs. No background or shadows, no frames, no stickers, absolutely no lettering or numbers. Six separate padded transparent full-color RGBA sprites, no overlapping, no clipping.
```

## BunnyLift.png

参考图为 BunnyService。

```text
Use case: professional hand-animated sprite sheet. Draw six new in-between action poses of the very same miniature plush lop bunny baker in the uploaded image, on a transparent landscape 3:2 canvas with EXACTLY 3 columns x 2 rows, six identical square cells that do not touch. Match original face, scale, warm lighting, white cream plush fibers, red gingham cap, pale pink ears, yellow apron with heart pocket and ivory sweater exactly. Waist-up, no legs. All six drawings face three-quarters screen RIGHT, concentrating on her work below with soft sweet open eyes and a smile. This is one continuous subtle reaching movement based on the top RIGHT and middle LEFT poses of the reference. Do not turn, keep torso position, costume, perspective, head, light and the size of the sack consistent. In EACH ONE is the SAME single brown kraft paper bakery bag with the SAME dark wheat symbol on the front. The bag is wide OPEN and planted in exactly the same position at lower RIGHT of the bunny's waist. The bunny's far paw on the RIGHT of the frame always grips the RIGHT edge of the sack to keep it open. No other objects. Her nearer paw on the LEFT of the frame is moving from LOW on the LEFT to HIGH over the opening of the bag, then INSIDE as if slipping in an imaginary loaf. Keep the moving paw EMPTY; we will add different loaves later.
Action frames from left to right. TOP ROW: (1) head and shoulders lean forward and DOWN, the leftmost arm reaches DOWN to the left of the paper bag, paw at hem level, well below the top edge of bag. (2) paw comes up to halfway up bag but beside it, just LEFT of bag. (3) moving paw lifted to level with opening but still on the left, arm slightly bent. BOTTOM ROW: (4) moving paw lifts to 1 paw height ABOVE the opening of the paper bag and towards the center, elbow bent high, a clear gap between paw and top of bag. (5) moving paw directly OVER the center of the opening of the bag; (6) the same moving paw is reaching DOWN into the open bag, the front lip of the bag hides the wrist, as in the middle LEFT pose of the uploaded sheet. Keep exactly two arms and only two round plush paws per bunny, no fingers, no disembodied paws. Do not draw any food or bread, no counter, no table. Warm, charming, fluffy. All six clearly separate on transparent alpha. NO borders, no floor, no drop shadow, no lettering or numbers, never crop an ear or bag or apron.
```

## Glance.png

参考图为 StreetGaze。每行从左到右依次为平视、到柜台后稍稍抬头、拿着纸袋平视。前两列的附加锚点标记眼睛中心。柜台动作共用第二列的头和身体，手臂使用 Puppets 的中列。

```text
Use case: intermediate poses for real animated 2D sprites in TinyShift. Edit this exact transparent atlas to add a small, deliberate change of gaze. Keep the identical 3 column x 4 row alignment, silhouettes, sizes and spacing and leave each character's TORSO UNCHANGED. Same detailed warm plush toy fur, soft shadows, embroidery, fabric and clothes as the reference. Portrait 3:4 transparent PNG. The same four tiny handmade animal plushies: brown teddy bear in denim overalls, white duckling in sailor outfit with anchor embroidered on cap, raccoon in moss sweater with striped tail, hedgehog in yellow raincoat. Exactly twelve individual cutouts. The two left columns are ARMLESS like the input, showing the head plus torso only. Each sprite ends at the bottom hem of the costume like the input. The third column holds exactly the same small folded wheat-marked kraft paper sack in its paws. All face SCREEN LEFT. Keep their bodies, shoulder sockets and feet-free waistline identical in all three columns.
The single change is the direction these little customers look in. ALL have OPEN glossy eyes, and are happy.
FIRST COLUMN: make each little animal look straight ahead to the LEFT at its own eye level. Lift its nose from the reference's downward gaze until its nose or beak tip is level with the eye, a gentle friendly neutral expression, a little smile. Side view. No arms.
SECOND COLUMN: same head and torso but LIFT its chin just another 12 degrees, now beginning to look at the counter, nose or beak slightly ABOVE the eye, eye OPEN and mouth open a little in a cheerful smile of recognition. NOT looking at the sky. No arms or paws in this middle column.
THIRD COLUMN: tiny toy character carrying the little brown bag with wheat logo with both paws and looking straight ahead to the left at eye level like column one, little content smile. Keep bag size and placement from the reference.
It is essential to preserve the toy's exact proportions, unique face, texture, head size, arm openings and the same height in every column. No toes, no legs, no shoes. Fully transparent isolated figures, clean negative space between EVERY silhouette, no grid lines or labels, no new props, no ground. No characters clipped.
```

## Strollers.png

参考图依次为 Puppets、Glance、Footsteps。每行是一个新街坊，分为身体、袖子和鞋。身体除了下摆还标出朝向镜头一侧的肩膀。

```text
Use case: production sprite atlas for a cozy handmade miniature bakery scene. Reference 1 is a STYLE AND LAYOUT example for separate puppet parts, reference 2 is the straight-ahead EYE LEVEL gaze guide, reference 3 is the matching single short leg with shoe. Replace every character with a new species. Original little upright plush animal townsfolk out for a stroll. Big round heads, tiny black bead eyes, sweet serene little smiles, fine fuzzy fur, warm cheek blush, tiny embroidered details, realistic miniature fabric, softly lit from upper right. Crisp alpha, no drawn outline.
One single TRANSPARENT PNG atlas. Portrait aspect 3:4. Exactly FOUR horizontal rows and THREE columns. Each ROW is a DIFFERENT animal. Read across a row as separate sewing pattern pieces, not poses. Do NOT draw any whole standing animals. Each row contains exactly these THREE DISCONNECTED ITEMS:
Column ONE, the biggest part at LEFT, the head with attached chunky coat TORSO for a cutout puppet, no arms attached (round bare sleeve socket only) and absolutely NO legs or feet. Short rounded lower hem. Looks straight ahead towards screen LEFT in near-profile with nose on left, as if walking. Muzzle level or a hair down, never looking up. Compact small tail on right. Head taller than torso, upright biped. Sleeves separate. Accessories or backpack attached on back only.
Column TWO, center, ONE matching detached stuffed arm, a rounded vertical sleeve hanging straight DOWN with tiny matching paw at bottom, just like the second column in the first reference. No body.
Column THREE, right, ONE matching detached SHORT FOOT with tiny short leg and boot. Same scale as arm. Left facing side view, toe pointing left, sole flat, just ONE shoe. No body.
Preserve clean transparent space all around EVERY part. Each part entirely within the cell, visible margins between rows and around all four edges. 12 elements total, 4 bodies only. No labels, text, guides, lines, no ground or shadow.
Rows from top to bottom:
1. Milky ivory lamb with fluffy curly head, a pink flower over its floppy ear, rose-pink knitted cardigan. Pink sleeve with ivory paw. Russet leather mary-jane shoe.
2. Soft blue-grey striped kitten with white muzzle, tiny mustard-yellow beret, teal sailor coat, little darker blue book satchel on its back. Teal sleeve white paw. Dark blue boot.
3. Little caramel squirrel with small fluffy curled tail and white tummy, moss green wool jacket and red dotted scarf. Green knitted sleeve chestnut paw. Cocoa boot.
4. Black and white baby panda in a tomato-red duffle coat with toggle buttons, tiny khaki backpack on its back. Red sleeve black paw. Brown boot.
```

## Neighbors.png

参考图依次为 Puppets、Glance、Footsteps。每行是一个新街坊，分为身体、袖子和鞋。身体除了下摆还标出朝向镜头一侧的肩膀。

```text
Use case: production sprite atlas for a cozy handmade miniature bakery scene. Reference 1 is a STYLE AND LAYOUT example for separate puppet parts, reference 2 is the straight-ahead EYE LEVEL gaze guide, reference 3 is the matching single short leg with shoe. Replace every character with a new species. Original little upright plush animal townsfolk out for a stroll. Big round heads, tiny black bead eyes, sweet serene little smiles, fine fuzzy fur, warm cheek blush, tiny embroidered details, realistic miniature fabric, softly lit from upper right. Crisp alpha, no drawn outline.
One single TRANSPARENT PNG atlas. Portrait aspect 3:4. Exactly FOUR horizontal rows and THREE columns. Each ROW is a DIFFERENT animal. Read across a row as separate sewing pattern pieces, not poses. Do NOT draw any whole standing animals. Each row contains exactly these THREE DISCONNECTED ITEMS:
Column ONE, the biggest part at LEFT, the head with attached chunky coat TORSO for a cutout puppet, no arms attached (round bare sleeve socket only) and absolutely NO legs or feet. Short rounded lower hem. Looks straight ahead towards screen LEFT in near-profile with nose on left, as if walking. Muzzle level or a hair down, never looking up. Compact small tail on right. Head taller than torso, upright biped. Sleeves separate. Accessories or backpack attached on back only.
Column TWO, center, ONE matching detached stuffed arm, a rounded vertical sleeve hanging straight DOWN with tiny matching paw at bottom, just like the second column in the first reference. No body.
Column THREE, right, ONE matching detached SHORT FOOT with tiny short leg and boot. Same scale as arm. Left facing side view, toe pointing left, sole flat, just ONE shoe. No body.
Preserve clean transparent space all around EVERY part. Each part entirely within the cell, visible margins between rows and around all four edges. 12 elements total, 4 bodies only. No labels, text, guides, lines, no ground or shadow.
Rows from top to bottom:
1. Tiny cinnamon spotted fawn with two very short fuzzy antlers, cream cheeks, cornflower blue denim overalls over ivory sweater and a yellow necktie. Ivory sleeve brown paw. Acorn-brown boot.
2. Little lemon and cream corgi with big upright ears and a sweet grin, pine green postman's cap, green coat, small brown rectangular letter satchel on its back. Green sleeve cream paw. Black leather boot.
3. Plump gray chinchilla mouse with round pink ears, light violet woollen coat with lilac buttons, pale yellow scarf. Lilac sleeve gray paw. Burgundy boot.
4. Plump little black and white penguin, tangerine beak, butter yellow fisherman beanie and orange knitted sweater. Orange sleeve with a black flipper tip. A single deep orange webbed foot with flat sole, no shoe.
```

## Aprons.png

内置 ImageGen 参考 Tomato、Bunny、Goods 和 FoxCarry 绘制的独立衣装、尾巴、袖子、爪子与道具。正常模式使用这些部件，脸部取自原角色图。低能耗模式保留原图集。

```text
Use case: stylized-concept, matching an existing handmade plush bakery. Make a production TRANSPARENT PNG sprite atlas of SEPARATE COSTUME PIECES AND ACCESSORIES for animated miniature cloth puppets. Use image 1 as exact FOX reference for denim, embroidery, sweater, scarf, tail and orange fur. Use image 2 as exact BUNNY reference for cream plush, puffy sleeves and yellow dress. Use image 3 for the tiny brown bag with one stamped wheat sprig. Use image 4 only for the look of the silver bakery tongs. All objects need the exact same finely detailed, sunny plush toy realism with gently highlighted fabric and fibers as the references, 3/4 view facing a little to viewer's RIGHT. No faces or heads here — these are isolated reusable toy clothes, a fluffy tail and hand props like a catalog of new doll accessories on clear alpha.
Exactly 9 completely SEPARATE cutouts. One item in each of nine evenly sized SQUARE tiles, 3 rows × 3 columns grid, one SQUARE canvas. Center every item in its own invisible square, as large as possible without clipping or touching its neighbors, clean negative space around each object and between rows. Objects are ready to rig, no ground, no backdrops, no drop shadows outside objects, no guides, no labels, text or outlines. No grid lines.
TOP ROW left to right
1. The fox's small, round, stuffed TORSO only, like an armless sleeveless doll's garment all the way to the waist with a WIDE flat bottom hem. Exact blue denim bib apron embroidered with gold wheat, two brass strap buttons and front pocket, cream knit shirt and golden-yellow polka-dot neckerchief tied on the LEFT. Show whole outfit, see reference 1. No tail, arms, legs or head.
2. The fox's BIG fluffy curved upright russet SQUIRREL-LIKE FOX TAIL ONLY. Match reference 1 with a large ivory fuzzy tip to the upper LEFT, deep orange body arching up on the left, and curving to a smaller tapered root at bottom RIGHT. No body.
3. The rabbit's little stuffed TORSO only. A sleeveless doll's complete butter-yellow short pleated pinafore, cream sweater bodice and collar, cute heart-embroidered front pocket edged in lace. Two straps with buttons. Natural flared skirt. No arms, head, ears or feet. Match reference 2.
MIDDLE ROW left to right
4. One detached soft SHORT rolled cream cable-knit sweater SLEEVE. Stands upright with a rounded top shoulder, plush gentle cylindrical shape, thick soft folded rolled cuff at BOTTOM. No paw, no fur, no other clothing.
5. One detached short, PUFFY ivory blouse SLEEVE of the bunny. Upholstered soft and plump, upright with rounded dome shoulder at TOP and small ruffled elastic gathered ivory cuff at BOTTOM, just like reference 2. No paw or hand.
6. One small upright OPEN brown kraft paper bag, facing front with a little of its side panel visible, dark wheat sprig stamp in the center, the open empty mouth facing up clearly visible. No handles. Match the folded bag in reference 3 but now OPEN to receive a croissant.
BOTTOM ROW left to right
7. Just one tiny russet orange fuzzy FOX toy paw, plump oval mitten in a relaxed closed grip, no thumb, no pads visible, no sleeve. Warm orange hairs.
8. Just one tiny warm white plush BUNNY toy paw, a plump slightly oval mitten in a relaxed closed grip, no thumb or pads visible, no sleeve. Match the bunny's ivory fur.
9. One tiny pair of shiny silver stainless steel bakery TONGS, in profile horizontal. Curved closed rounded hinge on the LEFT and two thin steel arms splaying a little apart, scalloped spoon tips on the RIGHT. Exactly the same shape as in image 4. No paw or sleeve, no food.
Entire canvas MUST be transparent. All nine objects separated and completely visible. No assembled animals. No humans.
```
