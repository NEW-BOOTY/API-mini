import torch.nn as nn
import numpy as np
from Explainable_AI_for_Black-Box_Models.model_explainer import explain_model_prediction
model = nn.Sequential(nn.Linear(10, 2), nn.Softmax(dim=1))
input_data = np.random.rand(1, 10)
feature_names = [f"f{i}" for i in range(10)]
explanation = explain_model_prediction(model, input_data, feature_names)
print("Explanation:", explanation)
