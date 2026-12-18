#!/usr/bin/env bash
# Render the demo GIF with VHS (https://github.com/charmbracelet/vhs).
#
#   demo/render.sh               renders each tape of this folder
#   demo/render.sh demo.tape     renders one tape
#
# A tape runs the Neovim of this machine with its real config, neo-tree and jdtls. The demo project
# is a throwaway Maven project, built again for each tape. JUnit and AssertJ must be in the local
# Maven repository (`mvn test-compile` in the project gets them).
# The project path shows in the demo, so keep it short: set DEMO_PROJECT to change it (the folder
# name must be `acme-shop`).
set -euo pipefail

demo_dir="$(cd "$(dirname "$0")" && pwd)"
export DEMO_PROJECT="${DEMO_PROJECT:-/tmp/acme-shop}"

if ! command -v vhs >/dev/null; then
    echo "vhs is not on PATH" >&2
    exit 1
fi
if [[ "$(basename "$DEMO_PROJECT")" != "acme-shop" ]]; then
    echo "DEMO_PROJECT must end with /acme-shop: the script deletes this folder" >&2
    exit 1
fi

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/nvim"
data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/nvim"

# Write one Java file: the source set (main or test), the last part of the package, the name of the
# type, then its source after the package line.
java_file() {
    local dir="$DEMO_PROJECT/src/$1/java/com/acme/$2"

    mkdir -p "$dir"
    printf 'package com.acme.%s;\n\n%s\n' "$2" "$4" >"$dir/$3.java"
}

# The project: a pom with JUnit and AssertJ, two packages, and a test for each class with logic.
build_project() {
    rm -rf "$DEMO_PROJECT"
    mkdir -p "$DEMO_PROJECT"

    cat >"$DEMO_PROJECT/pom.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>

    <groupId>com.acme</groupId>
    <artifactId>acme-shop</artifactId>
    <version>1.0.0</version>

    <properties>
        <maven.compiler.release>21</maven.compiler.release>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
    </properties>

    <dependencies>
        <dependency>
            <groupId>org.junit.jupiter</groupId>
            <artifactId>junit-jupiter</artifactId>
            <version>5.12.2</version>
            <scope>test</scope>
        </dependency>
        <dependency>
            <groupId>org.assertj</groupId>
            <artifactId>assertj-core</artifactId>
            <version>3.27.7</version>
            <scope>test</scope>
        </dependency>
    </dependencies>

    <build>
        <plugins>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-compiler-plugin</artifactId>
                <version>3.15.0</version>
            </plugin>
        </plugins>
    </build>
</project>
XML

    java_file main order Order 'import java.math.BigDecimal;

public record Order(String id, BigDecimal price, int quantity) {
}'
    java_file main order PriceCalculator 'import java.math.BigDecimal;

public class PriceCalculator {

    public BigDecimal total(Order order) {
        BigDecimal quantity = BigDecimal.valueOf(order.quantity());
        return order.price().multiply(quantity);
    }
}'
    java_file main order OrderService 'import java.math.BigDecimal;

public class OrderService {

    private final PriceCalculator prices;

    public OrderService(PriceCalculator prices) {
        this.prices = prices;
    }

    public BigDecimal total(Order order) {
        return prices.total(order);
    }
}'
    java_file main pricing Discount 'import java.math.BigDecimal;

public record Discount(String code, BigDecimal percent) {
}'
    java_file test order PriceCalculatorTest 'import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;

import org.junit.jupiter.api.Test;

class PriceCalculatorTest {

    @Test
    void multipliesThePriceByTheQuantity() {
        Order order = new Order("A-1", new BigDecimal("2.50"), 4);

        BigDecimal total = new PriceCalculator().total(order);

        assertThat(total).isEqualByComparingTo("10");
    }
}'
    java_file test order OrderServiceTest 'import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;

import org.junit.jupiter.api.Test;

class OrderServiceTest {

    @Test
    void returnsTheTotalOfAnOrder() {
        OrderService service = new OrderService(new PriceCalculator());
        Order order = new Order("A-1", new BigDecimal("3"), 2);

        assertThat(service.total(order)).isEqualByComparingTo("6");
    }
}'
    java_file test pricing DiscountTest 'import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;

import org.junit.jupiter.api.Test;

class DiscountTest {

    @Test
    void keepsItsCode() {
        Discount discount = new Discount("WINTER", new BigDecimal("10"));

        assertThat(discount.code()).isEqualTo("WINTER");
    }
}'
}

# Render one tape with a new project, then remove what the editor wrote outside the project.
render_tape() {
    local tape="$1" history_copy file project_path path_name path_hash workspace

    build_project

    # Keep the picker histories of snacks.nvim as they are: keep a copy of the history files and put
    # them back after the render, with their times.
    history_copy="$(mktemp -d)"
    for file in "$data_dir"/snacks/*.history; do
        if [[ -f "$file" ]]; then
            cp -p "$file" "$history_copy/"
        fi
    done

    # Without the tmux variables: a window key of the editor must not reach the tmux session of this shell.
    (cd "$demo_dir" && env -u TMUX -u TMUX_PANE vhs "$tape")

    for file in "$history_copy"/*.history; do
        if [[ -f "$file" ]]; then
            cp -p "$file" "$data_dir/snacks/"
        fi
    done
    rm -rf "$history_copy"

    # State that the editor wrote for the demo folder: the session of persistence.nvim and undo files
    # (named with the path), the list of harpoon (SHA-256 of the path) and the jdtls workspace (the
    # folder name and the first 8 characters of that hash).
    project_path="$(cd "$DEMO_PROJECT" && pwd -P)"
    path_name="${project_path//\//%}"
    path_hash="$(printf '%s' "$project_path" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1)"
    rm -f "$state_dir/sessions/$path_name.vim" "$state_dir/undo/$path_name%"* "$data_dir/harpoon/$path_hash.json"

    # jdtls writes its workspace while it stops: wait for its process, then remove the folder.
    workspace="jdtls/acme-shop-${path_hash:0:8}"
    for _ in {1..30}; do
        pgrep -f "$workspace" >/dev/null || break
        sleep 1
    done
    rm -rf "${cache_dir:?}/$workspace"
}

if [[ $# -gt 0 ]]; then
    tapes=("$@")
else
    tapes=()
    for file in "$demo_dir"/*.tape; do
        tapes+=("$(basename "$file")")
    done
fi

for tape in "${tapes[@]}"; do
    render_tape "$tape"
done
