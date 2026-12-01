package com.campus.convert.domain.dto;

import lombok.Data;

@Data
public class FormatPreferenceRequest {
    private boolean jpgJpeg;
    private boolean docDocx;
    private boolean pptPptx;
    private boolean tifTiff;
}
