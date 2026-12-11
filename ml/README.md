# ML

Image classification of crop leaf diseases for tomato, wheat and rice.

## Current status

Tomato model v1 is done and exported: `models/onnx/efficientnet_b0_tomato.onnx` (EfficientNet-B0, 10 classes, 16.07 MB, single file, opset 17, dynamic batch, 224x224 RGB, raw logits). Class order is in `models/labels.json`. ONNX Runtime output matches PyTorch (max difference 4.4e-5, same predictions).

Next: test v1 on real field photos, then train v2 (stronger field augmentation, field data), then wheat and rice.

## Folder structure

```
ml/
├── configs/        # one config per experiment (model, image size, lr, epochs, seed)
├── data/           # raw, interim, processed, field_test (images are not in git, see data/README.md)
├── notebooks/      # compare.ipynb (phase 1) and tomato_v1_efficientnet_b0.ipynb (v1 training, 10-seed comparison, ONNX export)
├── src/
│   ├── data/       # loading, cleaning, splitting, augmentation
│   ├── models/     # model definitions (MobileNetV3, EfficientNetB0, ConvNeXt-Tiny)
│   ├── training/   # training loop
│   ├── evaluation/ # metrics, confusion matrix, field-test evaluation
│   ├── export/     # ONNX export and the 10 reference images check
│   └── inference/  # prediction helper that matches docs/MODEL_SPEC.md
├── models/
│   ├── checkpoints/ # training weights (not in git)
│   └── onnx/        # exported models handed to the backend
├── experiments/results/ # metrics tables per run, comparison results
├── reports/             # comparison.csv, p5_summary.csv
│   └── figures/         # confusion matrices, Grad-CAM, charts for the documentation
└── tests/
```

## Roles

| Who | Works in |
|-----|----------|
| AI 1 (lead) | `src/models`, `src/training`, `src/evaluation`, `experiments/` |
| AI 2 | `data/`, `src/data`, field test set, training for the remaining crops |
| Both | `src/export`, `models/onnx`, `docs/MODEL_SPEC.md` |

## Candidate models

| Model | Why |
|-------|-----|
| MobileNetV3 | Smallest and fastest, designed for mobile |
| EfficientNetB0 | Balanced, stable transfer learning |
| ConvNeXt-Tiny | Likely the highest accuracy, but heavier |

## Phase 1: comparison on tomato

Same split (70/15/15, stratified, seed 42), augmentation and epochs (3 head + 8 fine-tune) for all models. Dataset: PlantVillage color, 10 tomato classes, 18,146 images after removing 14 exact duplicates. Test set: 2,722 images. Full code: [`notebooks/compare.ipynb`](notebooks/compare.ipynb), numbers: [`experiments/results/`](experiments/results/).

| Metric | MobileNetV3-Large | EfficientNet-B0 | ResNet50 |
|--------|-------------------|-----------------|----------|
| Accuracy | 0.9934 | 0.9934 | 0.9956 |
| Macro F1 | 0.9916 | 0.9928 | 0.9954 |
| Real-field test set accuracy | pending | pending | pending |
| ONNX size (MB) | ~17 | ~16 | ~94 |
| CPU inference time (ms, batch 1) | 18.5 | 33.8 | 129.4 |

Notes:
- ConvNeXt-Tiny was replaced by ResNet50 as the heavier baseline. Add ConvNeXt-Tiny later if needed.
- PlantVillage images are lab photos on plain backgrounds and the split is random, so these numbers are optimistic. The real-field test set is the number that matters.
- Size column is the PyTorch checkpoint size from the notebook; the ResNet50 ONNX is 94.0 MB (above the 50 MB limit, so it goes to GitHub Releases if needed).

## Phase 1b: EfficientNet-B0 baseline vs P5 preprocessing (10 seeds each)

EfficientNet-B0 was trained 10 times with the plain baseline and 10 times with the P5 variant (CLAHE preprocessing). Test set: 1,815 images. Numbers are mean +- std over 10 seeds. Files: [`reports/comparison.csv`](reports/comparison.csv), [`reports/p5_summary.csv`](reports/p5_summary.csv).

| Metric | Baseline | P5 |
|--------|----------|----|
| Accuracy | 0.9967 +- 0.0011 | 0.9965 +- 0.0016 |
| Macro F1 | 0.9958 +- 0.0017 | 0.9959 +- 0.0019 |

The two are statistically identical, so P5 gives no gain and is dropped.

## v1 (current model)

EfficientNet-B0, baseline training (no CLAHE), seed 0, trained once more as a single final model and exported to ONNX. It is the reference for everything after it. PlantVillage is lab data, so v1 is not expected to hold this accuracy on field photos.

## Phase 2: next steps

1. Test v1 on a held-out set of real field images (PlantDoc). Used for testing only, never for training.
2. Train v2 with strong field augmentation, field data and optionally CBAM, and compare it to v1 on the field set.
3. Temperature scaling and an abstain option for low-confidence predictions.
4. Update this README and `docs/MODEL_SPEC.md` with the final model.
5. Take the chosen model to wheat and rice. If two models differ by under 1%, take the lighter one.


## Known limitations of v1 (to be addressed in v2)

- Trained only on PlantVillage (lab photos, plain backgrounds). Accuracy on real field photos is not measured yet and is expected to be lower.
- No real field photos in training or testing so far. A held-out field set (PlantDoc) will be used for testing only.
- Confidence is not calibrated and the model always predicts one of the 10 classes, even for a non-leaf or unclear photo. Temperature scaling and an abstain option are planned.
- Tomato only. Wheat and rice are not trained yet.

## Rules

- Split by source (the same leaf must not appear in train and test).
- Keep a separate test set of real photos taken in the field with a phone.
- Report Macro F1 and the confusion matrix, not only accuracy.
- Export to ONNX early and check it against `docs/MODEL_SPEC.md`.
- ONNX files under about 50 MB can be committed in `models/onnx/`; larger ones go to GitHub Releases.
