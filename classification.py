from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report


def get_classifier():
    return LogisticRegression(
        class_weight="balanced",
        solver="lbfgs",
    )


def report(y_true, y_pred):
    return classification_report(y_true, y_pred)
