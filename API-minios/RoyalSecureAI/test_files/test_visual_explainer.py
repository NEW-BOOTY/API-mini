import torch
from Explainable_AI_for_Black-Box_Models.neural_visual_explainer import visual_explainer
model = torch.nn.Sequential(torch.nn.Linear(10, 5), torch.nn.ReLU(), torch.nn.Linear(5, 2))
input_data = torch.tensor(np.random.rand(1, 10), dtype=torch.float32)
result = visual_explainer(model, input_data)
print("Visualization:", result["image"][:50], "...")
