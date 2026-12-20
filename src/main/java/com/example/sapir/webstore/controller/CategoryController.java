
package com.example.sapir.webstore.controller;

import com.example.sapir.webstore.entity.Category;
import com.example.sapir.webstore.repository.CategoryRepository;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/categories")
public class CategoryController {

    private final CategoryRepository repository;

    public CategoryController(CategoryRepository repository) {
        this.repository = repository;
    }

    public record CategoryRequest(
            @NotBlank @Size(max = 100) String name) {
    }

    public record CategoryResponse(Long id, String name) {
    }

    @GetMapping
    public List<CategoryResponse> getAllCategories() {
        return repository.findAll().stream()
                .map(c -> new CategoryResponse(c.getId(), c.getName()))
                .toList();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public CategoryResponse createCategory(
            @Valid @RequestBody CategoryRequest request) {

        if (repository.findByName(request.name()).isPresent()) {
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT, "Category already exists");
        }

        Category category = repository.save(
                new Category(request.name()));

        return new CategoryResponse(
                category.getId(), category.getName());
    }
}
