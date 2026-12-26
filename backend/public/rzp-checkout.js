const pay = document.getElementById("pay"),
  message = document.getElementById("status");
function start() {
  if (!window.Razorpay) {
    message.textContent = "Could not load Razorpay. Reload to retry.";
    return;
  }
  const checkout = new window.Razorpay({
    key: pay.dataset.key,
    order_id: pay.dataset.order,
    amount: Number(pay.dataset.amount),
    currency: "INR",
    name: "BenGo",
    description: "Test membership",
    theme: { color: "#5835cc" },
    handler: () => {
      pay.hidden = true;
      message.textContent =
        "Return to BenGo now. Your server will verify this test payment.";
    },
  });
  checkout.on("payment.failed", () => {
    message.textContent =
      "Payment failed. Retry in checkout or return to BenGo.";
  });
  checkout.open();
}
pay.onclick = start;
start();
