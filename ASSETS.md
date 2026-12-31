# Материалы Game of Narek

В игре использованы три материала Poly Haven в исходном разрешении 1024 × 1024. Авторы публикуют их под [CC0](https://polyhaven.com/license).

| Файл в project/art/terrain | Материал | Авторы |
| --- | --- | --- |
| asphalt_02_diff_1k.jpg, asphalt_02_nor_gl_1k.jpg | [Asphalt 02](https://polyhaven.com/a/asphalt_02) | Rob Tuytel |
| forest_floor_diff_1k.jpg | [Forest Floor](https://polyhaven.com/a/forest_floor) | eye-candy.xyz |
| rock_face_diff_1k.jpg, rock_face_nor_gl_1k.jpg | [Rock Face](https://polyhaven.com/a/rock_face) | Greg Zaal, Dario Barresi |

Атлас крон `conifers.png` построен скриптом `qa/bake_forest.gd` в Godot. Воспроизвести его из корня репозитория можно командой `godot --headless --path project --script ../qa/bake_forest.gd`.

Купе, попутные машины, элементы дороги, скалы и разметка созданы из геометрии в проекте. Небо, облака, краска, ржавчина и деформации кузова рассчитываются в Godot.

Звуки в `project/audio/*.wav` оригинальные, процедурно синтезированные специально для Game of Narek из осцилляторов и фильтрованного шума; внешние записи не использованы. Для воспроизведения исходных WAV: `python qa/bake_audio.py` (NumPy и SciPy нужны только для генерации, не для запуска игры).
