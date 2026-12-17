def compute_stats(values):
    if not values:
        return {"count": 0, "mean": 0.0}
    return {
        "count": len(values),
        "mean": sum(values) / len(values),
    }
