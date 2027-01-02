# Материалы Game of Narek

В игре использованы три материала Poly Haven в исходном разрешении 1024 × 1024. Авторы публикуют их под [CC0](https://polyhaven.com/license).

| Файл в project/art/terrain | Материал | Авторы |
| --- | --- | --- |
| asphalt_02_diff_1k.jpg, asphalt_02_nor_gl_1k.jpg | [Asphalt 02](https://polyhaven.com/a/asphalt_02) | Rob Tuytel |
| forest_floor_diff_1k.jpg | [Forest Floor](https://polyhaven.com/a/forest_floor) | eye-candy.xyz |
| rock_face_diff_1k.jpg, rock_face_nor_gl_1k.jpg | [Rock Face](https://polyhaven.com/a/rock_face) | Greg Zaal, Dario Barresi |

Атлас крон `conifers.png` построен скриптом `qa/bake_forest.gd` в Godot. Воспроизвести его из корня репозитория можно командой `godot --headless --path project --script ../qa/bake_forest.gd`.

Атлас ветвей сакуры `sakura.png` генерируется из веток и отдельных лепестков командой `godot --headless --path project --script ../qa/bake_sakura.gd`. Зелёные кусты используют тот же силуэт с отдельным оттенком.

Купе, попутные машины, элементы дороги, скалы и разметка созданы из геометрии в проекте. Заснеженные горы и канатную дорогу строит `project/world/winter.gd`, японские дома, колоннады, тории и сакуры — `project/world/japan.gd`. Небо, облака, снежинки, лепестки, краска, ржавчина и деформации кузова рассчитываются в Godot.

Звуки двигателя и движения (CC0 1.0, публичные HQ MP3-превью декодированы в моно 24 кГц, фильтрованы, обрезаны и зациклены там, где требуется):
- `engine_idle.wav`: [car_idle_loop.wav](https://freesound.org/people/AndrewAlexander/sounds/369053/) — AndrewAlexander.
- `engine.wav`: [Car acceleration inside](https://freesound.org/people/billgrip/sounds/490849/) — billgrip.
- `road.wav`: [Interior Audi A6 2014](https://freesound.org/people/janbezouska/sounds/537766/) — janbezouska.
- `start.wav`: [Engine start](https://freesound.org/people/Guran89/sounds/459367/) — Guran89.
- Остальные `project/audio/*.wav` — оригинальные процедурные эффекты из осцилляторов и фильтрованного шума. `python qa/bake_audio.py` воспроизводит их; `qa/prepare_engine_samples.py` готовит записи. NumPy и SciPy нужны только для подготовки ассетов.


## Audio realism preview (после 0.9.0)

Новый микс не содержит музыки. Используются реальные полевые записи и оригинальные короткие механические эффекты. Указанные источники — CC0 1.0, лицензия подтверждена на страницах Freesound; публичные HQ MP3-превью преобразованы в моно PCM16/24 кГц. Исходные MP3 и длинные WAV не включаются в репозиторий или APK.

| Ассет | Источник / автор | SHA-256 исходного HQ preview |
| --- | --- | --- |
| engine.wav | [Car acceleration inside](https://freesound.org/people/billgrip/sounds/490849/) — billgrip, более длинный стабильный диапазон салонной записи | 08fc0e8245391999eaeea7af5d88d29f7248d71fc1321d6d59dd453c26d81468 |
| engine_high.wav | [Car Engine Contact Recording-Mini Cooper S 2019.wav](https://freesound.org/people/TheLittleCrow/sounds/669618/) — TheLittleCrow, устойчивый диапазон около 123 Гц, мягко отфильтрованный контактный микрофон | 5f487dd82d5c4a75e44e651dcaa9c48617d36c0e475cb167987ebc57dba9f07d |
| gravel.wav | [Car driving on a gravel dirt road, close recording of front wheel from outside](https://freesound.org/people/felix.blume/sounds/685231/) — felix.blume | 2ccfbacf5e6d7196f16525d3549b299907569fef30a6f1f0f2ebe4925d33f3cc |
| skid.wav | [Chrysler LHS tire squeal 01](https://freesound.org/people/audible-edge/sounds/71736/) — audible-edge, мягкий участок реального трения шины, приглушён | 13d94db3651156da567c71bc6e7eed62db5db08d173c97f00752b54a43cf081f |

Оставлены ранее указанные CC0 `engine_idle.wav`, `start.wav`; `road.wav` обработан из прежней записи салона (жанр — движение, не музыка): удалён нижний моторный гул, чтобы не дублировать двигатель. Синтетическая периодическая 56-Гц модуляция гравия удалена полностью. Фон ветра и мастерской — оригинальная апериодическая шумовая фактура, переходы и интерфейс — оригинальные затухающие механические шумовые импульсы без электронных пищалок. Данные с конечным запасом громкости и зацикленными стыками хранятся без дополнительной компрессии Godot, всего менее 1,8 МБ PCM.

Воспроизведение генерации на Python/NumPy/SciPy/FFmpeg: сохраните HQ preview в `build/audio-source/<id>.mp3`, сверив SHA-256 выше. Затем:

```sh
mkdir -p build/audio-source
# <id> = 490849 669618 685231 71736
for id in 490849 669618 685231 71736; do
  ffmpeg -i "build/audio-source/$id.mp3" -ar 24000 -ac 1 "build/audio-source/$id.wav"
done
git show dad6a104b86d6e1a53c83fc52d8b85ec9bd1409e:project/audio/road.wav > build/audio-source/road-baseline.wav
python3 qa/refine_audio.py build/audio-source
godot --headless --path project --import
godot --headless --path project --script ../qa/audio_test.gd
godot --headless --path project --script ../qa/audio_capture.gd -- "$PWD/build/actual-mix.wav"
```

`road-baseline.wav` SHA-256: `3e2afa4c01736ea2d7741a0bc4bf59caddf3b97699cc7455fb55e16225358844`.
`audio_capture.gd` записывает настоящий master bus Godot: гараж, запуск,
холостой ход, разгон с переключениями, сброс газа, торможение и пауза.
В QA используются настоящие действия HUD; запись headless/Dummy не является
проверкой акустики динамиков конкретного устройства.


## PBR 0.7.5

В мобильные атласы `surface_color.jpg` и `surface_pbr.png` упакованы карты
Diffuse, tangent normal (OpenGL), roughness и ambient occlusion. Все восемь
исходных материалов получены от Poly Haven под CC0, пять новых перечислены ниже.
Три исходных (Asphalt 02, Forest Floor, Rock Face) дополнены соответствующими
normal/ARM-картами. RGB исходного цвета нормализован до оттенков серого, чтобы
сохранить авторскую палитру домов и окружения; RGBA второго атласа = Normal X,
Normal Y, Roughness, AO. Мипы, защитные поля и затухание детализации на расстоянии
сохраняют ограниченный мобильный бюджет. `qa/pack_pbr.py` воспроизводит упаковку
из официальных 1k JPG.

| Материал | Авторы |
| --- | --- |
| [Wood Planks Grey](https://polyhaven.com/a/wood_planks_grey) | Rob Tuytel |
| [Roof Tiles 14](https://polyhaven.com/a/roof_tiles_14) | Rob Tuytel |
| [Rough Plaster 03](https://polyhaven.com/a/rough_plaster_03) | Rob Tuytel |
| [Concrete Wall 008](https://polyhaven.com/a/concrete_wall_008) | Charlotte Baglioni, Dario Barresi |
| [Metal Plate](https://polyhaven.com/a/metal_plate) | Rob Tuytel |

Новая краска, окисление, резина и диски купе — оригинальные процедурные материалы;
модель, маркировка и дополнительные детали тоже созданы в проекте.

### Геометрия 0.7.5, второй проход

`project/art/fastback.gd` — новая оригинальная модель панелей купе, выпуклых
стёкол и плавной задней стойки. Призматические задние фонари и круглые передние
фары построены в `coupe.gd`. Сторонние автомобильные модели и марки не используются.

Ближние хвойные деревья в `project/world/conifer.gd` состоят из объёмного ствола
и пространственно расположенных ветвей. `spruce_bough.png` — оригинальная
процедурная хвоя, воспроизводимая командой `python qa/bake_bough.py` (Pillow).
Это не фотография и не заимствованная модель. Дальние деревья сохраняют прежний
лёгкий атлас. Мансарды, каменная кладка, карнизы и криволинейные крыши домов
созданы процедурно в существующих сценариях маршрутов; исходные PBR-материалы
и их лицензии не изменены.

## Realism preview (отдельная ветка)

Новая геометрия скал — настоящие сканы Poly Haven под CC0: [Rock 09](https://polyhaven.com/a/rock_09) и [Rock 05](https://polyhaven.com/a/rock_05). Исходные glTF получены с официального API; контрольные MD5 проверены. Blender свёл сетки до 350 и 550 треугольников с нормалями для существующей пакетной геометрии с текстурой Rock Face. Скрипт воспроизведения: `qa/bake_rock_meshes.py`.

Хвоя и кора: [Pine Tree 01](https://polyhaven.com/a/pine_tree_01), Rico Cilliers и Rob Tuytel, CC0. Использованы исходные карты twig diffuse/alpha и bark diffuse, собранные в два атласа по 512 px. Дальний LOD — два настоящих рендера исходных моделей [Pine Sapling Small](https://polyhaven.com/a/pine_sapling_small), CC0, в Blender Cycles; `qa/bake_pine_impostors.py` + `qa/pack_real_foliage.py`. Исходные тяжёлые модели не входят в APK.

Кузов: фотоматериал [Rusty Metal 02](https://polyhaven.com/a/rusty_metal_02), Rob Tuytel, CC0. Normal XY, roughness и полученная из исходной хромы маска коррозии упакованы в `car_corrosion.png` (1024 px). `qa/pack_car_corrosion.py` воспроизводит упаковку. Маска обнуляется при реставрации: окраска, уровень отделки и повреждения сохраняются.

Панорамы неба: оригинальные фотографии Poly Haven [Wasteland Clouds (Pure Sky)](https://polyhaven.com/a/wasteland_clouds_puresky), [Snow Field 2 (Pure Sky)](https://polyhaven.com/a/snow_field_2_puresky), [Evening Road 01 (Pure Sky)](https://polyhaven.com/a/evening_road_01_puresky), CC0. Источники HDR 2K проверены по MD5; `qa/pack_skies.py` создаёт компактные цветокорректированные JPG; азимут самой яркой области совмещен с источником освещения, экспозиция и горизонт адаптированы под камеру. Это настоящие фотографии неба, не генерация облаков.

## HUD preview

Цифры приборной панели: Barlow Condensed Bold, Copyright 2017 The Barlow Project Authors (https://github.com/jpt/barlow), SIL Open Font License 1.1. Немодифицированный файл и полный текст лицензии находятся в `project/ui/fonts/`. Русские подписи используют штатный шрифт Godot. Все контуры, тахометр, педали и иконки рисуются векторно кодом игры.

## Refinement of original coupe
The indexed body sections, wheel arches, stamped wheel centres, rolled
bumpers, optical segments, curved glass and seats are original procedural
geometry in the existing `art/fastback.gd`, `art/coupe.gd` and
`art/coachwork.gd` builders. No third-party vehicle model was copied or
included. The corrosion map and three licensed sky photographs documented
above are reused for player materials; no new texture downloads are
needed. The contact-shadow mesh is a lightweight underbody/tire
approximation, not screen-space ambient occlusion. A/B renders are
reproducible using `qa/quality_capture.gd` with a graphical renderer.


## KX-81 — original player car

`project/art/vehicles/Narek-KX81-v5.glb` is the owner's approved original
KX-81 v5 study, created for Game of Narek. No trademarked or third-party
car model was imported. Asset SHA-256:
`10cf0ab83de6b243aac6951ad3772ed1132fed5ea66152281f2ccb38fcb86440`.
The game's material adapters preserve its geometry, all four independent
wheel nodes and original mesh material roles. Photo corrosion/sky sources
listed above are reused. The aero kits are generated in the game.

## 0.9.0 wheels

The editable Blender scene is `qa/source/KX81-Wheels.blend`. Its game export is
`project/art/vehicles/KX81-Wheels.glb`. The workshop combines a seven-pair
factory alloy, six-spoke bronze R21 or ten-blade polished R21 with a touring,
sport or semi-slick casing. The three tyre moulds have different grooves,
shoulder cuts and sidewall lettering. The game uses one surface each for
tyre, alloy, ventilated rotor and the retained v5 caliper. Only the first
three rotate. Both sides use the same tread direction.

Rebuild from the repository root with Python 3, NumPy, Pillow, the DejaVu
Sans Condensed Bold Oblique font, Blender 4.3.2 and Godot 4.8.

```sh
python3 qa/bake_tyres.py
blender -b --factory-startup --python-exit-code 1 -P qa/kx81_wheels.py -- --render
godot --headless --path project --import
godot --headless --path project --script ../qa/wheels_test.gd
godot --headless --path project --script ../qa/steering_test.gd
```

The script exports just the seven part meshes, then saves an editable scene
with packed textures, a studio and a reference v5 caliper to
`build/wheels/KX81-Wheels.blend`. Toggle a Rim and a Tyre in the Outliner
to edit another pairing. Omit `-- --render` to skip the three Cycles stills.
Godot extracts the embedded normal and rubber maps beside the GLB. The
catalogue IDs, prices, collision model, four hardpoints and suspension
insets come from the existing game.

## Original workshop preview

The rebuilt NAREK service bay is authored in `project/garage/bay.gd`
and rendered by `studio.gd`. Static concrete, steelwork, shutters, tools,
open tyres, floor drains, trolley jack, compressor and lift columns are
original procedural geometry, batched by material. No third-party game
assets or workshop designs were imported. The existing photographic
Poly Haven concrete/metal atlas provides the fine normal, AO and roughness
maps; bespoke procedural wear and stains are layered over its textures.
The bay lighting uses a single shadow-casting key light and restrained
fill lights. No additional real-time reflection or postprocessing pass.
The existing wheel, vehicle, weather, economy and touch UI are unchanged.

Capture at both mobile view sizes with
`python3 qa/capture_garage.py` (software Vulkan, Xvfb, Godot 4.8).
The preview workflow captures the exact 0.9.0 baseline with the same
camera, profile and user actions.

### Workshop equipment — original Blender models
`project/art/garage/Narek-Workshop-Props.glb` is authored for this game by the reproducible Blender 4.3 script `qa/workshop_props.py`, in metres, from custom bevelled extrusions, turned profiles, folded steel, machined tools and assembly details. No third-party geometry or GTA assets. Material-batched static mesh, no collision or gameplay changes. Existing licensed Poly Haven material atlas supplies wear/normal/roughness; the existing original KX81 touring tyre color/normal maps supply the real UV-mapped casing grooves. To edit or regenerate: `blender -b -t 2 --python qa/workshop_props.py`. To inspect/edit the complete model before export, run the script from Blender's Scripting workspace.

### Narek's workshop and audio test build

The mobile renderer uses one shadowed spotlight, five unshadowed local lights and an analytic reflection of the overhead fixtures and windows in the indoor glass and paint shaders. The bay is assembled at runtime from batches without a secondary lightmap UV set. Contact shading uses the following baked data plus a rotating footprint under the car. The scene does not require LightmapGI, SSAO or SSR.

- `blender -b -t 2 --python-exit-code 1 --python qa/workshop_props.py` (Blender 4.3.2) builds the drawer, cable, mug, cloth and service equipment. It samples 20 short rays per vertex across the assembled meshes and writes linear visibility into GLB vertex colours. Tyres keep their own UV wrap and KX-81 maps.
- `python3 qa/bake_workshop_floor.py` (NumPy, SciPy, Pillow) creates `floor_masks.png`. RGBA stores oil, tyre marks, cement wear and contact visibility over a single 20 × 12 m area. Import as data, with mipmaps and no alpha-border correction.
- `python3 qa/workshop_prints.py` (Pillow) draws the original garage fascia, two illustrated KX-81 runs, a January calendar, fictional number plates and posters in `workshop_prints.png`. Lettering uses the existing Barlow Condensed Bold font under the OFL. No imported logos or personal photographs.
- Run `godot --headless --path project --import` and `python3 qa/capture_garage_props.py --motion` from the repository root with Godot 4.8, Xvfb and software Vulkan. The home, front and rear frames use the gameplay camera. Detail frames move the same camera for inspection and hide the HUD. The clip uses the garage rotation signal at 72 positions and is encoded offline at 24 fps. The baseline uses the same script with `--baseline` at commit `96c3584c357f9f94aad6af66608e94cc63df891a`.


## Dolomites elevation backdrops (terrain realism preview)

Terrain Tiles was accessed on 2027-01-02 from [Registry of Open Data on AWS](https://registry.opendata.aws/terrain-tiles/), via [Mapzen/Terrain Tiles Skadi N46E011](https://s3.amazonaws.com/elevation-tiles-prod/skadi/N46/N46E011.hgt.gz). Source gzip SHA-256: `1be1b2c230ba569c5574ada2d687e48bf06227f9984505ab078a430f70980917`. [Data sources / attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md): Europe terrain data produced using Copernicus data and information funded by the European Union – EU-DEM layers; global SRTM terrain data courtesy of the U.S. Geological Survey. The open source terrain dataset is separate from the game's MIT-licensed code.

The two non-georeferenced in-game backdrops are transformed, cropped interpretations of the real terrain. The alpine view samples 46.572°N, 11.671°E, bearing 98°; the snowy view samples 46.822°N, 11.54°E, bearing 80°. Horizontal dimensions are compressed, the road corridor is carved out to keep the existing streaming route, and elevation is scaled for the camera. The game uses one 137×91 contiguous indexed mesh per route (12,467 vertices, 24,480 triangles, one material), not repeated decorative mountain instances. The authoring script `qa/bake_alpine_dem.py` bakes height data, albedo, tangent-space residual normals and roughness using the existing licensed rock/forest material photos; their original attribution above still applies. No runtime network or DEM service is required.

To reproduce, download the source gzip above, verify its SHA-256, then run `python qa/bake_alpine_dem.py N46E011.hgt.gz project` with NumPy, SciPy and Pillow. The raw 1° DEM is not bundled. Baked elevation hashes: Alpine `fe39193dc4b00ff067268fc6eb75012ae1093558ae6b285c655c99c87b683a16`; winter `9742811b05fc37fc3be5be9e603a8653496c846a547e3b33af3ca286f650108f`.

