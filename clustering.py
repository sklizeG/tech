from sklearn.cluster import KMeans


def get_clusterer(n_clusters=3):
    return KMeans(n_clusters=n_clusters, n_init=10)
