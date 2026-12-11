# Tomato leaf disease: v1 (EfficientNet-B0) vs five published papers

This file records the numbers of the model we are building on, v1
(EfficientNet-B0), next to the numbers reported by the five papers we based
the pipeline on. It is a documentation record, not a benchmark: the splits and
test sets are not the same, so the accuracies are not directly comparable. The
differences are listed below the table.

Machine-readable version: [`paper_comparison.csv`](paper_comparison.csv).

## Comparison table

| Work | Model | Dataset | Test images | Accuracy | Macro F1 |
|------|-------|---------|-------------|----------|----------|
| **ours, v1** | **EfficientNet-B0** | PlantVillage tomato, 18,146 | 1,815 | **0.9939** | **0.9913** |
| P1, Muzaki & Ifriza 2026 | EfficientNet-B0 + MobileNetV2, weighted soft voting | PlantVillage tomato, 18,160 | 1,816 | 0.9515 | 0.9417 |
| P2, Roy et al. 2026 | TomaNet-6H + Grad-CAM | PlantVillage tomato, 18,160 | not stated | 0.9742 | 0.9660 |
| P3, Mugisha et al. 2025 | Distilled MobileNetV3 (Swin teacher) | PlantVillage tomato, 18,160 | not stated | 0.9240 | not reported |
| P4, Ouamane et al. 2024 | Pretrained CNN + HOWSVD-MDA | PlantVillage tomato | not stated | 0.9836 | not reported |
| P5, Ahmed et al. 2022 | MobileNetV2 + CLAHE | PlantVillage tomato | not stated | 0.9930 | not reported |

Our other runs (MobileNetV3-Large, ResNet50, the CLAHE variant) were model
selection experiments and are not part of this comparison. They are kept in
`ml/reports/comparison.csv` and `ml/README.md`.

## What each paper did

**P1, Muzaki & Ifriza (2026).** Trains EfficientNet-B0 and MobileNetV2
separately and combines them with three decision-level voting strategies:
hard voting with confidence tie-breaking, soft voting, and weighted soft
voting with weights found by grid search. PlantVillage tomato, 18,160
original images, stratified 80/10/10 (14,528 / 1,816 / 1,816). Class
imbalance is handled with cost-sensitive learning. The best single model is
EfficientNet-B0 at 94.05% accuracy and 0.9266 macro F1; the best ensemble is
weighted soft voting at 95.15% and 0.9417. McNemar's test shows that soft and
weighted soft voting beat the best single model, while hard voting does not.

**P2, Roy et al. (2026).** Proposes TomaNet-6H, a modified CNN with residual
connections, using colour space transformation plus CLAHE as preprocessing,
and Grad-CAM for interpretability. About 7M parameters, 68.4 ms per image.
PlantVillage tomato, 18,160 images, 80:10:10 split. Reports 97.42% test
accuracy and 96.60% macro F1.

**P3, Mugisha et al. (2025).** Knowledge distillation for edge devices: a Swin
Transformer teacher transfers attention maps and logits to a MobileNetV3
student. PlantVillage-Tomato, 18,160 images, 70/20/10 split. The distilled
student reaches 92.4% test accuracy at 34 ms per inference. The teacher's
accuracy is quoted as 93.1% in one place and 95.9% in another; the student
number is the one used here.

**P4, Ouamane et al. (2024), Neural Computing and Applications.** Combines pretrained CNNs with higher-order
whitened singular value decomposition and multiple discriminant analysis
(HOWSVD-MDA) to improve the feature space. Reports 98.36% on PlantVillage and
89.39% on a Taiwan dataset, the second being the useful number for how these
models travel to another source.

**P5, Ahmed et al. (2022).** A lightweight MobileNetV2 with CLAHE illumination
correction and runtime augmentation, aimed at low-end devices. Reports 99.30%
accuracy with a 9.60 MB model and 4.87M FLOPs. This is the source of the CLAHE
variant we tested as P5 and then dropped.

## Why the numbers are not directly comparable

1. **Different splits.** We use 80/10/10 with a 1,815-image test set. P1 and P2
   use 80/10/10 with 1,816 test images; P3 uses 70/20/10. A different split
   holds out different images.
2. **Different dataset versions.** P1 mentions an augmented 61,486-image,
   39-class version before reducing to the 18,160 tomato images. We use the raw
   tomato folder only.
3. **Duplicate removal.** We remove 14 exact duplicates by MD5 before
   splitting, giving 18,146 images. Papers that keep duplicates can score
   higher, because the same leaf can appear in both train and test.
4. **Metric reporting.** P3, P4 and P5 report accuracy only. Macro F1 is the
   fairer metric on this class distribution (Yellow Leaf Curl Virus has 5,357
   images, Mosaic virus 373), so accuracy alone overstates performance.
5. **No field data anywhere.** Every row above, ours included, is measured on
   PlantVillage: lab photos on plain backgrounds. None of these numbers says
   anything about a phone photo taken in a field.

## What our work adds

- A single exported ONNX file (16.07 MB, opset 17, dynamic batch), verified
  against PyTorch and shipped to a real backend instead of staying a notebook
  number. `docs/MODEL_SPEC.md` is the contract with the backend, and
  `ml/tests/golden/` holds ten reference images with the expected outputs so
  the backend can prove its preprocessing matches.
- A measured preprocessing decision: CLAHE over 10 seeds gave 0.9965 against
  0.9967 for the plain baseline, inside one standard deviation, so v1 keeps
  the plain baseline.
- An end-to-end system: image upload, authentication, diagnosis history and a
  disease knowledge base behind the classifier.
- The honest next step, which none of the five papers takes: evaluation on
  real field photos, then v2 trained with field data.

## Sources

- P1: Muzaki, H. N., Ifriza, Y. N. (2026). Comparative Analysis of
  Decision-Level Ensemble Voting Strategies for Tomato Leaf Disease
  Classification Using EfficientNet-B0 and MobileNetV2. *Recursive Journal of
  Informatics* 4(2). doi:10.15294/rji.v4i2.61961
- P2: Roy, S., Khan, S., Gupta, N., Jain, A., Panwar, A., Alomary, F. O.,
  Aljohani, A., Qamar, S. (2026). TomaNet-6H: towards transparent plant disease
  detection using a modified CNN with Grad-CAM for tomato leaves. *Frontiers in
  Plant Science* 17:1970111. doi:10.3389/fpls.2026.1970111
- P3: Mugisha, S., Kisitu, R., Tushabe, F. (2025). Hybrid Knowledge Transfer
  through Attention and Logit Distillation for On-Device Vision Systems in
  Agricultural IoT. arXiv:2504.16128
- P4: Ouamane, A., Chouchane, A., Himeur, Y., Debilou, A., Amira, A., Atalla,
  S., Mansoor, W., Al Ahmad, H. (2024). Enhancing plant disease detection: a
  novel CNN-based approach with tensor subspace learning and HOWSVD-MDA.
  *Neural Computing and Applications*. doi:10.1007/s00521-024-10454-1
- P5: Ahmed, S., Hasan, M. B., Ahmed, T., Sony, M. R. K., Kabir, M. H. (2022).
  Less is More: Lighter and Faster Deep Neural Architecture for Tomato Leaf
  Disease Classification. arXiv:2109.02394
