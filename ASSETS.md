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
