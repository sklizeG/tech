from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report


def get_classifier():
    return LogisticRegression(
        max_iter=5000,
        class_weight="balanced",
    )


def report(y_true, y_pred):
    return classification_report(y_true, y_pred)
