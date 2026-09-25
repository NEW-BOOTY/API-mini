import torch
from Privacy-Preserving_AI_Algorithms.differential_privacy_engine import differential_privacy_engine
data = [(torch.tensor(np.random.rand(32, 10), dtype=torch.float32), torch.tensor(np.random.randint(0, 2, 32), dtype=torch.long)) for _ in range(10)]
model = torch.nn.Sequential(torch.nn.Linear(10, 2), torch.nn.Softmax(dim=1))
result = differential_privacy_engine(model, data, epsilon=1.0, delta=1e-5, clip_norm=1.0, framework='pytorch')
print("Model:", result)
