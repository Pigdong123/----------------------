package com.campus.convert.domain.dto;

import lombok.Data;

@Data
public class BatchItemResult {

    private String clientItemId;
    private boolean success;
    private Long taskId;
    private String status;
    private Integer errorCode;
    private String errorCodeName;
    private String message;
}
