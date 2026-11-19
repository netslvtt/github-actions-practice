package main

import (
	"database/sql"
	"encoding/json"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"time"

	_ "github.com/lib/pq"
)

type item struct {
	ID   int    `json:"id"`
	Name string `json:"name"`
}

func env(key, fallback string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return fallback
}

func main() {
	dsn := url.URL{
		Scheme:   "postgres",
		User:     url.UserPassword(env("DB_USER", "app"), os.Getenv("DB_PASSWORD")),
		Host:     net.JoinHostPort(env("DB_HOST", "db"), env("DB_PORT", "5432")),
		Path:     "/" + env("DB_NAME", "appdb"),
		RawQuery: "sslmode=disable",
	}
	db, err := sql.Open("postgres", dsn.String())
	if err != nil {
		log.Fatal(err)
	}
	defer db.Close()

	mux := http.NewServeMux()
	mux.HandleFunc("GET /api/items", func(w http.ResponseWriter, r *http.Request) {
		rows, err := db.QueryContext(r.Context(), "SELECT id, name FROM items ORDER BY id")
		if err != nil {
			log.Printf("items query: %v", err)
			http.Error(w, "Database unavailable", http.StatusInternalServerError)
			return
		}
		defer rows.Close()

		items := make([]item, 0)
		for rows.Next() {
			var value item
			if err := rows.Scan(&value.ID, &value.Name); err != nil {
				log.Printf("scan item: %v", err)
				http.Error(w, "Cannot read items", http.StatusInternalServerError)
				return
			}
			items = append(items, value)
		}
		if err := rows.Err(); err != nil {
			log.Printf("read items: %v", err)
			http.Error(w, "Cannot read items", http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		if err := json.NewEncoder(w).Encode(items); err != nil {
			log.Printf("write items: %v", err)
		}
	})
	mux.Handle("/", http.FileServer(http.Dir(env("STATIC_DIR", "/app/static"))))

	server := &http.Server{
		Addr:              ":" + env("HTTP_PORT", "8080"),
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
	}
	log.Printf("listening on %s", server.Addr)
	log.Fatal(server.ListenAndServe())
}
