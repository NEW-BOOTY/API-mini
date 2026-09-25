import torch
import torch.nn as nn
import numpy as np
from Privacy-Preserving_AI_Algorithms.federated_learning_optimizer import federated_learning_optimizer, Client
clients = [Client(np.random.rand(100, 10), np.random.randint(0, 2, 100)) for _ in range(3)]
global_model = nn.Sequential(nn.Linear(10, 2), nn.Softmax(dim=1))
result = federated_learning_optimizer(clients, global_model, rounds=2, learning_rate=0.01, framework='pytorch')
print("Final model:", result)
