package main

import (
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"io"
	"log"
	"net/http"
	"sync"
	"time"
)

// Only agentgateway can reach this listener. It supplies the peer certificate
// from the TLS handshake and the thumbprint from the verified JWT.
func checkBinding(w http.ResponseWriter, r *http.Request) {
	var input struct {
		Certificate string `json:"certificate"`
		Thumbprint  string `json:"thumbprint"`
	}
	err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 16<<10)).Decode(&input)
	block, _ := pem.Decode([]byte(input.Certificate))
	if err != nil || block == nil || block.Type != "CERTIFICATE" {
		http.Error(w, "certificate binding required", http.StatusForbidden)
		return
	}

	digest := sha256.Sum256(block.Bytes)
	thumbprint := base64.RawURLEncoding.EncodeToString(digest[:])
	if subtle.ConstantTimeCompare([]byte(thumbprint), []byte(input.Thumbprint)) != 1 {
		http.Error(w, "certificate binding mismatch", http.StatusForbidden)
		return
	}
	w.WriteHeader(http.StatusOK)
}

type data struct {
	Value string `json:"value"`
}

func main() {
	var mu sync.Mutex
	current := data{Value: "initial"}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	})
	mux.HandleFunc("POST /binding", checkBinding)
	mux.HandleFunc("GET /data", func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		result := current
		mu.Unlock()
		writeData(w, result)
	})
	mux.HandleFunc("PUT /data", func(w http.ResponseWriter, r *http.Request) {
		var update data
		decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4<<10))
		if decoder.Decode(&update) != nil || decoder.Decode(new(any)) != io.EOF {
			http.Error(w, "invalid value", http.StatusBadRequest)
			return
		}
		mu.Lock()
		current = update
		mu.Unlock()
		writeData(w, update)
	})
	server := &http.Server{
		Addr:              "127.0.0.1:8080",
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
	}
	log.Fatal(server.ListenAndServe())
}

func writeData(w http.ResponseWriter, result data) {
	w.Header().Set("Content-Type", "application/json")
	if err := json.NewEncoder(w).Encode(result); err != nil {
		log.Print(err)
	}
}
