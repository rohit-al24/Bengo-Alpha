const share = document.getElementById("share"),
  info = document.getElementById("status");
let file;
share.disabled = true;
fetch("?pdf=view")
  .then(async (r) => {
    if (!r.ok) throw Error();
    file = new File([await r.blob()], "BenGo-certificate.pdf", {
      type: "application/pdf",
    });
    share.disabled = false;
  })
  .catch(() => {
    info.textContent = "Reopen your certificate in BenGo to refresh the link.";
  });
share.onclick = async () => {
  try {
    if (!navigator.canShare?.({ files: [file] })) throw Error();
    await navigator.share({ files: [file], title: "My BenGo certificate" });
  } catch (e) {
    if (e.name !== "AbortError")
      info.textContent =
        "Save the PDF and share it from your Downloads folder on this device.";
  }
};
