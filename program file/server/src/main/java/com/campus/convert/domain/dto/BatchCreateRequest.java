package com.campus.convert.domain.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

@Data
@Schema(description = "创建批次请求")
public class BatchCreateRequest {

    @Size(max = 80, message = "批次名称最多80字")
    private String name;

    @Valid
    @NotEmpty(message = "批次至少包含一个文件")
    private List<BatchItemRequest> items;
}
