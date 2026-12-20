package main

import (
	"context"
	"crypto/tls"
	"encoding/binary"
	"fmt"
	"os"
	"strconv"
	"time"

	"github.com/confluentinc/confluent-kafka-go/schemaregistry"
	"github.com/linkedin/goavro"
	kafka "github.com/segmentio/kafka-go"
	"github.com/segmentio/kafka-go/sasl/plain"
)

func main() {
	topic := os.Getenv("TOPIC")
	offset, err := strconv.ParseInt(os.Getenv("OFFSET"), 10, 64)
	if err != nil {
		panic(err)
	}

	client, err := schemaregistry.NewClient(&schemaregistry.Config{
		BasicAuthCredentialsSource: "USER_INFO",
		SchemaRegistryURL:          os.Getenv("SCHEMA_URL"),
		BasicAuthUserInfo:          os.Getenv("SCHEMA_CREDS"),
	})
	if err != nil {
		panic(err)
	}

	dialer := &kafka.Dialer{
		Timeout:   10 * time.Second,
		DualStack: true,
		TLS:       &tls.Config{},
		SASLMechanism: plain.Mechanism{
			Username: os.Getenv("BROKER_USERNAME"),
			Password: os.Getenv("BROKER_PASSWORD"),
		},
	}

	reader := kafka.NewReader(kafka.ReaderConfig{
		Brokers:   []string{os.Getenv("BROKER")},
		Topic:     topic,
		Partition: 0,
		Dialer:    dialer,
	})
	defer reader.Close()
	if err := reader.SetOffset(offset); err != nil {
		panic(err)
	}

	m, err := reader.ReadMessage(context.Background())
	if err != nil {
		fmt.Println(err)
		return
	}

	fmt.Printf("Topic:     %s\n", m.Topic)
	fmt.Printf("Time:      %s\n", m.Time)
	fmt.Println()
	fmt.Printf("Partition: %d\n", m.Partition)
	fmt.Printf("Offset:    %d\n", m.Offset)
	fmt.Println()
	if m.Offset != offset {
		fmt.Printf("Requested offset %d unavailable\n", offset)
		return
	}
	if len(m.Value) == 0 {
		fmt.Println("Null or empty value")
		return
	}
	fmt.Printf("Bytes:     %v\n", m.Value)
	fmt.Printf("String:    %s\n", m.Value)
	fmt.Printf("Magic:     %v\n", m.Value[0] == 0)
	if m.Value[0] != 0 {
		return
	}
	if len(m.Value) < 5 {
		fmt.Println("Truncated schema header")
		return
	}
	fmt.Printf("Bytes:     %v\n", m.Value[1:5])
	fmt.Printf("Schema ID: %d\n", binary.BigEndian.Uint32(m.Value[1:]))

	schema, err := client.GetBySubjectAndID(fmt.Sprintf("%s-value", topic), int(binary.BigEndian.Uint32(m.Value[1:])))
	if err != nil {
		panic(err)
	}
	fmt.Printf("\nSchema:\n%s\n\n", schema.Schema)

	codec, err := goavro.NewCodec(schema.Schema)
	if err != nil {
		panic(err)
	}
	native, _, err := codec.NativeFromBinary(m.Value[5:])
	if err != nil {
		panic(err)
	}
	fmt.Printf("Deserialized:\n%v\n", native)
}
