async function loadItems() {
  const status = document.querySelector("#status");
  const list = document.querySelector("#items");
  try {
    const response = await fetch("/api/items");
    if (!response.ok) throw new Error("API unavailable");
    const items = await response.json();
    for (const item of items) {
      const row = document.createElement("li");
      row.textContent = item.name;
      list.append(row);
    }
    status.textContent = items.length ? "" : "Записей пока нет.";
  } catch {
    status.textContent = "Не удалось загрузить записи.";
  }
}

loadItems();
