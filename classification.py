from sklearn.linear_model import LogisticRegression


def get_classifier():
    return LogisticRegression(
        max_iter=5000,
        class_weight="balanced",
    )
