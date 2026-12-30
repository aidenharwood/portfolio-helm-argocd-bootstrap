kubectl apply -k https://github.com/argoproj/argo-cd/manifests/crds?ref=stable

ARGOCD_NAMESPACE="argocd" # e.g. argo-cd
ARGOCD_RELEASENAME="bootstrap-argocd" # e.g. argo-cd
REPO_DIR="/tmp/$ARGOCD_RELEASENAME"

for crd in "applications.argoproj.io" "applicationsets.argoproj.io" "appprojects.argoproj.io"; do
    kubectl label --overwrite crd $crd app.kubernetes.io/managed-by=Helm
    kubectl annotate --overwrite crd $crd meta.helm.sh/release-namespace="$ARGOCD_NAMESPACE"
    kubectl annotate --overwrite crd $crd meta.helm.sh/release-name="$ARGOCD_RELEASENAME"
done

git clone https://github.com/aidenharwood/portfolio-helm-argocd-bootstrap.git $REPO_DIR

# Host fixes: no-op unless this machine has an affected NIC (prompts for sudo if it does)
bash $REPO_DIR/host/e1000e-no-tso.sh

# Host fix: network policies only cover IPv4, so block IPv6 from pods (prompts for sudo)
bash $REPO_DIR/host/no-pod-ipv6.sh

helm upgrade --install --take-ownership --create-namespace --dependency-update --namespace $ARGOCD_NAMESPACE $ARGOCD_RELEASENAME $REPO_DIR

rm -rf $REPO_DIR