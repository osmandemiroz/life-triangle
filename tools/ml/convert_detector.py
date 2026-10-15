"""
Builds SafeZoneDetector.mlpackage, the object detector embedded in the app.

The detector is D-FINE (Apache-2.0, https://github.com/Peterande/D-FINE) with
weights pretrained on Objects365's 365 everyday categories. The app only reads
the categories listed in `RoomObjectDetector.swift`; the rest are ignored.

The exported model takes a 640x640 RGB image (stretched, not letterboxed, as
D-FINE was trained) and returns, for each of its 300 queries:
  * scores: [1, 300, 366] sigmoid class probabilities (index = Objects365 id, 0 unused)
  * boxes:  [1, 300, 4]   cx, cy, w, h, normalized to 0...1

Usage (Python 3.11, torch 2.7, coremltools 9):
  python convert_detector.py convert --dfine /path/to/D-FINE \
      --config configs/dfine/objects365/dfine_hgnetv2_m_obj365.yml \
      --weights dfine_m_obj365.pth --out SafeZoneDetector.mlpackage
  python convert_detector.py check --dfine /path/to/D-FINE ... --images room1.jpg room2.jpg
"""

import argparse
import os
import sys
import time

import numpy as np
import torch
import torch.nn as nn
from PIL import Image

INPUT_SIZE = 640

# Objects365 v2 names; index i is category id i + 1.
OBJECTS365 = [
    "Person", "Sneakers", "Chair", "Other Shoes", "Hat", "Car", "Lamp", "Glasses", "Bottle", "Desk",
    "Cup", "Street Lights", "Cabinet/shelf", "Handbag/Satchel", "Bracelet", "Plate", "Picture/Frame",
    "Helmet", "Book", "Gloves", "Storage box", "Boat", "Leather Shoes", "Flower", "Bench",
    "Potted Plant", "Bowl/Basin", "Flag", "Pillow", "Boots", "Vase", "Microphone", "Necklace", "Ring",
    "SUV", "Wine Glass", "Belt", "Monitor/TV", "Backpack", "Umbrella", "Traffic Light", "Speaker",
    "Watch", "Tie", "Trash bin Can", "Slippers", "Bicycle", "Stool", "Barrel/bucket", "Van", "Couch",
    "Sandals", "Basket", "Drum", "Pen/Pencil", "Bus", "Wild Bird", "High Heels", "Motorcycle",
    "Guitar", "Carpet", "Cell Phone", "Bread", "Camera", "Canned", "Truck", "Traffic cone", "Cymbal",
    "Lifesaver", "Towel", "Stuffed Toy", "Candle", "Sailboat", "Laptop", "Awning", "Bed", "Faucet",
    "Tent", "Horse", "Mirror", "Power outlet", "Sink", "Apple", "Air Conditioner", "Knife",
    "Hockey Stick", "Paddle", "Pickup Truck", "Fork", "Traffic Sign", "Balloon", "Tripod", "Dog",
    "Spoon", "Clock", "Pot", "Cow", "Cake", "Dining Table", "Sheep", "Hanger",
    "Blackboard/Whiteboard", "Napkin", "Other Fish", "Orange/Tangerine", "Toiletry", "Keyboard",
    "Tomato", "Lantern", "Machinery Vehicle", "Fan", "Green Vegetables", "Banana", "Baseball Glove",
    "Airplane", "Mouse", "Train", "Pumpkin", "Soccer", "Skiboard", "Luggage", "Nightstand",
    "Tea pot", "Telephone", "Trolley", "Head Phone", "Sports Car", "Stop Sign", "Dessert", "Scooter",
    "Stroller", "Crane", "Remote", "Refrigerator", "Oven", "Lemon", "Duck", "Baseball Bat",
    "Surveillance Camera", "Cat", "Jug", "Broccoli", "Piano", "Pizza", "Elephant", "Skateboard",
    "Surfboard", "Gun", "Skating and Skiing shoes", "Gas stove", "Donut", "Bow Tie", "Carrot",
    "Toilet", "Kite", "Strawberry", "Other Balls", "Shovel", "Pepper", "Computer Box",
    "Toilet Paper", "Cleaning Products", "Chopsticks", "Microwave", "Pigeon", "Baseball",
    "Cutting/chopping Board", "Coffee Table", "Side Table", "Scissors", "Marker", "Pie", "Ladder",
    "Snowboard", "Cookies", "Radiator", "Fire Hydrant", "Basketball", "Zebra", "Grape", "Giraffe",
    "Potato", "Sausage", "Tricycle", "Violin", "Egg", "Fire Extinguisher", "Candy", "Fire Truck",
    "Billiards", "Converter", "Bathtub", "Wheelchair", "Golf Club", "Briefcase", "Cucumber",
    "Cigar/Cigarette", "Paint Brush", "Pear", "Heavy Truck", "Hamburger", "Extractor",
    "Extension Cord", "Tong", "Tennis Racket", "Folder", "American Football", "earphone", "Mask",
    "Kettle", "Tennis", "Ship", "Swing", "Coffee Machine", "Slide", "Carriage", "Onion",
    "Green beans", "Projector", "Frisbee", "Washing Machine/Drying Machine", "Chicken", "Printer",
    "Watermelon", "Saxophone", "Tissue", "Toothbrush", "Ice cream", "Hot-air balloon", "Cello",
    "French Fries", "Scale", "Trophy", "Cabbage", "Hot dog", "Blender", "Peach", "Rice",
    "Wallet/Purse", "Volleyball", "Deer", "Goose", "Tape", "Tablet", "Cosmetics", "Trumpet",
    "Pineapple", "Golf Ball", "Ambulance", "Parking meter", "Mango", "Key", "Hurdle", "Fishing Rod",
    "Medal", "Flute", "Brush", "Penguin", "Megaphone", "Corn", "Lettuce", "Garlic", "Swan",
    "Helicopter", "Green Onion", "Sandwich", "Nuts", "Speed Limit Sign", "Induction Cooker", "Broom",
    "Trombone", "Plum", "Rickshaw", "Goldfish", "Kiwi fruit", "Router/modem", "Poker Card",
    "Toaster", "Shrimp", "Sushi", "Cheese", "Notepaper", "Cherry", "Pliers", "CD", "Pasta", "Hammer",
    "Cue", "Avocado", "Hami melon", "Flask", "Mushroom", "Screwdriver", "Soap", "Recorder", "Bear",
    "Eggplant", "Board Eraser", "Coconut", "Tape Measure/Ruler", "Pig", "Showerhead", "Globe",
    "Chips", "Steak", "Crosswalk Sign", "Stapler", "Camel", "Formula 1", "Pomegranate", "Dishwasher",
    "Crab", "Hoverboard", "Meatball", "Rice Cooker", "Tuba", "Calculator", "Papaya", "Antelope",
    "Parrot", "Seal", "Butterfly", "Dumbbell", "Donkey", "Lion", "Urinal", "Dolphin",
    "Electric Drill", "Hair Dryer", "Egg tart", "Jellyfish", "Treadmill", "Lighter", "Grapefruit",
    "Game board", "Mop", "Radish", "Baozi", "Target", "French", "Spring Rolls", "Monkey", "Rabbit",
    "Pencil Case", "Yak", "Red Cabbage", "Binoculars", "Asparagus", "Barbell", "Scallop", "Noddles",
    "Comb", "Dumpling", "Oyster", "Table Tennis paddle", "Cosmetics Brush/Eyeliner Pencil",
    "Chainsaw", "Eraser", "Lobster", "Durian", "Okra", "Lipstick", "Cosmetics Mirror", "Curling",
    "Table Tennis",
]
assert len(OBJECTS365) == 365


def label_name(index):
    return OBJECTS365[index - 1] if 1 <= index <= 365 else f"#{index}"


def load_model(dfine_dir, config, weights):
    sys.path.insert(0, dfine_dir)
    from src.core import YAMLConfig  # noqa: E402  (D-FINE's own config loader)

    cwd = os.getcwd()
    os.chdir(dfine_dir)
    try:
        cfg = YAMLConfig(config)
    finally:
        os.chdir(cwd)
    if "HGNetv2" in cfg.yaml_cfg:
        cfg.yaml_cfg["HGNetv2"]["pretrained"] = False
    from src.zoo.dfine.dfine_decoder import Integral  # noqa: E402

    Integral.forward = integral_forward
    checkpoint = torch.load(weights, map_location="cpu")
    state = checkpoint["ema"]["module"] if "ema" in checkpoint else checkpoint["model"]
    cfg.model.load_state_dict(state)
    return cfg.model.deploy()


class PlainMultiheadAttention(nn.Module):
    """Same math as a batch-first `nn.MultiheadAttention` in eval mode, written with plain matmuls.

    coremltools can't convert the fused attention PyTorch traces for `nn.MultiheadAttention`.
    D-FINE never passes an attention mask at inference, so masks aren't supported here.
    """

    def __init__(self, source):
        super().__init__()
        self.heads = source.num_heads
        self.head_dim = source.embed_dim // source.num_heads
        dim = source.embed_dim
        # Separate projections, so each weight is a constant the converter can see.
        self.q, self.k, self.v = (nn.Linear(dim, dim) for _ in range(3))
        with torch.no_grad():
            for index, projection in enumerate((self.q, self.k, self.v)):
                projection.weight.copy_(source.in_proj_weight[index * dim:(index + 1) * dim])
                projection.bias.copy_(source.in_proj_bias[index * dim:(index + 1) * dim])
        self.out_proj = source.out_proj

    def forward(self, query, key, value, attn_mask=None, **_):
        assert attn_mask is None, "attention masks are not used at inference"
        batch, length, _ = query.shape

        def split(x, projection):
            return projection(x).reshape(batch, -1, self.heads, self.head_dim).transpose(1, 2)

        q = split(query, self.q) * (self.head_dim ** -0.5)
        k = split(key, self.k)
        v = split(value, self.v)
        attention = torch.softmax(q @ k.transpose(-2, -1), dim=-1)
        out = (attention @ v).transpose(1, 2).reshape(batch, length, -1)
        return self.out_proj(out), None


def integral_forward(self, x, project):
    """D-FINE's `Integral.forward` as a matrix product: coremltools' `linear` needs a 2-D weight."""
    shape = x.shape
    x = torch.softmax(x.reshape(-1, self.reg_max + 1), dim=1)
    x = (x @ project.reshape(-1, 1)).reshape(-1, 4)
    return x.reshape(list(shape[:-1]) + [-1])


def replace_attention(module):
    for name, child in module.named_children():
        if isinstance(child, nn.MultiheadAttention):
            setattr(module, name, PlainMultiheadAttention(child))
        else:
            replace_attention(child)
    return module


class Exportable(nn.Module):
    """D-FINE without its top-k post-processing: per-query class probabilities and boxes."""

    def __init__(self, model):
        super().__init__()
        self.model = model

    def forward(self, image):
        outputs = self.model(image)
        return torch.sigmoid(outputs["pred_logits"]), outputs["pred_boxes"]


def preprocess(path):
    image = Image.open(path).convert("RGB")
    resized = image.resize((INPUT_SIZE, INPUT_SIZE), Image.BILINEAR)
    array = np.asarray(resized, dtype=np.float32) / 255.0
    return image, resized, torch.from_numpy(array).permute(2, 0, 1).unsqueeze(0)


def top_detections(scores, boxes, threshold=0.35, limit=25):
    """Best class per query, sorted by score."""
    scores = np.asarray(scores)[0]
    boxes = np.asarray(boxes)[0]
    labels = scores.argmax(-1)
    best = scores.max(-1)
    order = np.argsort(-best)
    found = []
    for q in order[:limit]:
        if best[q] < threshold:
            break
        found.append((label_name(int(labels[q])), float(best[q]), boxes[q].round(3).tolist()))
    return found


def convert(args):
    import coremltools as ct

    model = Exportable(replace_attention(load_model(args.dfine, args.config, args.weights))).eval()
    example = torch.rand(1, 3, INPUT_SIZE, INPUT_SIZE)
    with torch.no_grad():
        # torch.export bakes the fixed input size into every shape; jit.trace would leave D-FINE's
        # per-level feature sizes as runtime integers, which coremltools can't convert.
        exported = torch.export.export(model, (example,), strict=False).run_decompositions({})

    mlmodel = ct.convert(
        exported,
        inputs=[ct.ImageType(name="image", shape=example.shape, scale=1 / 255.0, color_layout=ct.colorlayout.RGB)],
        outputs=[ct.TensorType(name="scores"), ct.TensorType(name="boxes")],
        minimum_deployment_target=ct.target.iOS17,
        compute_precision=ct.precision.FLOAT16 if args.precision == "fp16" else ct.precision.FLOAT32,
        convert_to="mlprogram",
    )
    mlmodel.short_description = (
        "SafeZone AR room object detector: D-FINE (Apache-2.0) pretrained on Objects365. "
        "640x640 RGB in; per-query class probabilities [1,300,366] (index = Objects365 id) and "
        "boxes [1,300,4] (cx, cy, w, h, normalized)."
    )
    mlmodel.author = "D-FINE authors (model), SafeZone AR (conversion)"
    mlmodel.license = "Apache-2.0 (D-FINE). Weights trained on Objects365; see its dataset terms."
    mlmodel.version = "1.0"
    mlmodel.user_defined_metadata["input_size"] = str(INPUT_SIZE)
    mlmodel.user_defined_metadata["labels"] = "|".join(OBJECTS365)
    if args.quantize == "int8":
        # Halves the download (38 → 19 MB); detections match the fp16 model to about ±0.02 score.
        from coremltools.optimize.coreml import (
            OpLinearQuantizerConfig, OptimizationConfig, linear_quantize_weights,
        )

        config = OptimizationConfig(global_config=OpLinearQuantizerConfig(
            mode="linear_symmetric", dtype="int8", granularity="per_channel"))
        mlmodel = linear_quantize_weights(mlmodel, config=config)
    mlmodel.save(args.out)
    print(f"Saved {args.out}")


def check(args):
    """Runs PyTorch and, if given, the converted Core ML model on the same images and compares."""
    model = Exportable(load_model(args.dfine, args.config, args.weights)).eval()
    mlmodel = None
    if args.mlmodel:
        import coremltools as ct

        mlmodel = ct.models.MLModel(args.mlmodel, compute_units=ct.ComputeUnit.ALL)

    for path in args.images:
        _, resized, tensor = preprocess(path)
        start = time.perf_counter()
        with torch.no_grad():
            scores, boxes = model(tensor)
        torch_ms = (time.perf_counter() - start) * 1000
        torch_found = top_detections(scores.numpy(), boxes.numpy(), args.threshold)
        print(f"\n== {os.path.basename(path)}  (torch {torch_ms:.0f} ms)")
        for name, score, box in torch_found:
            print(f"  torch  {score:.2f}  {name:<22} {box}")
        if mlmodel is not None:
            start = time.perf_counter()
            out = mlmodel.predict({"image": resized})
            coreml_ms = (time.perf_counter() - start) * 1000
            coreml_found = top_detections(out["scores"], out["boxes"], args.threshold)
            print(f"  -- Core ML ({coreml_ms:.0f} ms)")
            for name, score, box in coreml_found:
                print(f"  coreml {score:.2f}  {name:<22} {box}")
            diff = np.abs(np.asarray(out["scores"]) - scores.numpy()).max()
            print(f"  max |score diff| = {diff:.4f}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["convert", "check"])
    parser.add_argument("--dfine", required=True, help="Path to a D-FINE checkout")
    parser.add_argument("--config", default="configs/dfine/objects365/dfine_hgnetv2_m_obj365.yml")
    parser.add_argument("--weights", required=True)
    parser.add_argument("--out", default="SafeZoneDetector.mlpackage")
    parser.add_argument("--precision", choices=["fp16", "fp32"], default="fp16")
    parser.add_argument("--quantize", choices=["int8", "none"], default="int8", help="Weight quantization")
    parser.add_argument("--mlmodel", help="Converted model to compare against (check)")
    parser.add_argument("--images", nargs="*", default=[])
    parser.add_argument("--threshold", type=float, default=0.35)
    args = parser.parse_args()
    args.weights = os.path.abspath(args.weights)
    convert(args) if args.command == "convert" else check(args)


if __name__ == "__main__":
    main()
