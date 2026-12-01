package com.campus.convert.domain.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.util.Map;

@Data
@Schema(description = "批次任务项")
public class BatchItemRequest {

    @Schema(description = "前端临时项ID")
    private String clientItemId;

    @NotNull(message = "源文件ID不能为空")
    private Long sourceFileId;

    @NotBlank(message = "目标格式不能为空")
    private String targetFormat;

    private Map<String, Object> params;
}
