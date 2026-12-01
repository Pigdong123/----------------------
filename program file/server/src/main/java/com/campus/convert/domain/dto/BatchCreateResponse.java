package com.campus.convert.domain.dto;

import lombok.Data;

import java.util.List;

@Data
public class BatchCreateResponse {

    private Long batchId;
    private String name;
    private String status;
    private int total;
    private int created;
    private int failed;
    private List<BatchItemResult> items;
}
